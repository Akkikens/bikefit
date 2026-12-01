import ActivityKit
import AVFoundation
import Foundation
import HealthKit
import UIKit
import UserNotifications

/// Spike 6: the phone interval player with the spec annex E background model.
/// 1 audio background mode plus playback session for spoken cues;
/// 2 every remaining step boundary pre scheduled as a local notification (the guaranteed cue if the process suspends);
/// 3 timing from wall clock dates, never accumulated timers; pause, previous and next rebuild the boundaries (PlayerTimeline);
/// 4 idle timer disabled while foregrounded;
/// 5 a Live Activity countdown rendered by the system;
/// 6 no promise of background haptics.
/// Every in process cue logs its actual versus expected time, so missing or late entries show when iOS suspended us.
@MainActor
final class PhonePlayer: ObservableObject {
    /// One player step. `sport` drives the Health workout type; `cue` is the prebuilt phrase ("Threshold, rep 2 of 2")
    /// that every voice, notification and announcement path uses, so they all say the same thing.
    struct Step {
        var name: String
        var seconds: TimeInterval
        var target: String? = nil
        var sport: Sport = .run
        var cue: String? = nil
        var spokenName: String { cue ?? name }
    }

    /// What the last session amounted to, for Today to close the loop. Cleared by the next start.
    struct Result: Equatable {
        var name: String
        /// The engine id of the planned session, so the result is credited to the right day. Nil for test runs.
        var engineID: String? = nil
        /// Active time: wall clock from start to end minus paused time. Skipped steps are not counted as done.
        var seconds: TimeInterval
        var completed: Bool
        /// True once the workout reached Health. False for smoke runs, denied access or an unfinished save.
        var saved: Bool = false
        /// When the athlete pressed start. Used for the share card and the optional Strava upload.
        var startedAt: Date? = nil
        /// False when the athlete ended without saving, or stopped inside the first minute. Such a run is not a
        /// finished session: nothing goes to Health and the plan does not mark it done.
        var recorded: Bool = true
    }

    /// A run shorter than this is treated as an accidental start: not saved to Health, not marked done.
    static let minimumRecordedSeconds: TimeInterval = 60

    /// A contiguous run of steps in one sport, with the wall clock interval the player actually spent in it.
    private struct Leg {
        var sport: Sport
        var start: Date
        var end: Date?
    }

    @Published private(set) var isRunning = false
    @Published private(set) var isPaused = false
    @Published private(set) var stepIndex = 0
    @Published private(set) var steps: [Step] = []
    @Published private(set) var now = Date()
    @Published var voiceOn = true
    @Published private(set) var lastResult: Result?

    private(set) var sessionName = ""
    private(set) var engineID: String?
    private(set) var sport: Sport = .run
    /// Every date the player works from. All timing rules live in PlayerTimeline, which has its own tests.
    private var timeline = PlayerTimeline(durations: [], start: Date())
    private var legs: [Leg] = []
    private var ticker: Timer?
    private var activity: Activity<PlayerActivityAttributes>?
    private let speech = AVSpeechSynthesizer()
    private let health = HKHealthStore()
    private let notificationPrefix = "trispike.boundary."
    private var notificationsAllowed = false
    /// Goes up on every start, pause, resume, skip and stop. Work that waits on the system (notification scheduling)
    /// checks it afterwards and stands down when a newer action has taken over.
    private var epoch = 0
    private var log: SpikeLog { SpikeLog.shared }

    /// Smoke mode (simulator, unattended): skips the notification and Health prompts, which cannot be answered headless.
    private(set) var smoke = false
    static let smokeTest: [Step] = (0..<3).map { Step(name: "Smoke \($0 + 1)", seconds: 5) }
    static let quickTest: [Step] = (0..<6).map { Step(name: $0.isMultiple(of: 2) ? "Work \($0 / 2 + 1)" : "Easy", seconds: 30) }
    static let specTest: [Step] = [Step(name: "Warm up", seconds: 300)]
        + (0..<3).flatMap { i in [Step(name: "Tempo \(i + 1)", seconds: 300), Step(name: "Easy", seconds: 120)] }
        + [Step(name: "Cool down", seconds: 240)]

    var totalSeconds: TimeInterval { steps.reduce(0) { $0 + $1.seconds } }
    /// Seconds of session time completed, excluding paused time.
    var elapsed: TimeInterval { timeline.elapsed(at: now) }
    var stepRemaining: TimeInterval {
        guard isRunning else { return 0 }
        return timeline.stepRemaining(at: now)
    }
    /// Active time so far, from the real start and without pauses. What a save would record.
    var activeSeconds: TimeInterval {
        guard isRunning else { return 0 }
        return timeline.activeSeconds(until: timeline.endDate(at: Date()))
    }

    func start(name: String, sport: Sport, steps: [Step], engineID: String? = nil, smoke: Bool = false) async {
        guard !isRunning, !steps.isEmpty else { return }
        self.engineID = engineID
        self.smoke = smoke
        sessionName = name
        self.sport = sport
        self.steps = steps
        lastResult = nil
        let startDate = Date()
        timeline = PlayerTimeline(durations: steps.map(\.seconds), start: startDate)
        legs = [Leg(sport: steps[0].sport, start: startDate, end: nil)]
        stepIndex = 0
        isRunning = true
        isPaused = false
        now = startDate
        epoch += 1
        log.record("player", "start \(name)", "\(steps.count) steps, \(Int(totalSeconds / 60)) min, ends \(timeline.sessionEnd.formatted(date: .omitted, time: .standard))")

        // Everything the athlete sees and hears starts now. The notification prompt and scheduling come after,
        // so a slow answer to the prompt never holds the clock, and a stop during it leaves nothing behind.
        configureAudio()
        startLiveActivity()
        UIApplication.shared.isIdleTimerDisabled = true
        speak("\(name). \(steps[0].spokenName), \(spoken(steps[0].seconds)).")
        startTicker()

        if smoke {
            log.record("player", "boundary notifications", "skipped in smoke mode")
        } else {
            let center = UNUserNotificationCenter.current()
            notificationsAllowed = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            log.record("player", "notification authorization", "\(notificationsAllowed)", pass: notificationsAllowed)
            // Still this session, and not paused or stopped while the prompt was up (a pause schedules again on resume).
            // A skip during the prompt found notifications not yet allowed, so the schedule is built here either way.
            guard isRunning, !isPaused, timeline.originalStart == startDate else { return }
            await rescheduleNotifications()
        }
    }

    func pause() {
        guard isRunning, !isPaused else { return }
        epoch += 1
        timeline.pause(at: Date())
        isPaused = true
        ticker?.invalidate()
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: notificationIDs)
        speak("Paused.")
        log.record("player", "pause", "at step \(stepIndex + 1)")
        updateLiveActivity()
    }

    func resume() async {
        guard isRunning, isPaused, let p = timeline.pausedAt else { return }
        epoch += 1
        let current = Date()
        timeline.resume(at: current)
        isPaused = false
        now = current
        speak("Resuming. \(steps[min(stepIndex, steps.count - 1)].spokenName).")
        log.record("player", "resume", String(format: "paused %.0f s", current.timeIntervalSince(p)))
        updateLiveActivity()
        startTicker()
        // Last, so a pause or skip tapped while this waits finds the player already consistent.
        await rescheduleNotifications()
    }

    /// Jump to the previous or next step; the step starts fresh from now.
    func skip(by delta: Int) async {
        guard isRunning else { return }
        let target = stepIndex + delta
        let current = Date()
        let reference = timeline.pausedAt ?? current
        guard timeline.skip(to: target, at: current) else { return }
        epoch += 1
        stepIndex = target
        noteStepEntered(target, at: reference)
        now = current
        speak("\(steps[target].spokenName), \(spoken(steps[target].seconds)).")
        log.record("player", delta < 0 ? "previous step" : "next step", "now step \(target + 1)")
        updateLiveActivity()
        if !isPaused { await rescheduleNotifications() }
    }

    func stop(save: Bool) async {
        guard isRunning else { return }
        epoch += 1
        ticker?.invalidate()
        ticker = nil
        let end = timeline.endDate(at: Date())
        let done = timeline.activeSeconds(until: end)
        // A run inside the first minute is an accidental start: nothing is saved and nothing is marked done.
        let record = save && done >= Self.minimumRecordedSeconds
        // Published before isRunning flips, so Today already has the result when the player dismisses.
        lastResult = Result(name: sessionName, engineID: engineID, seconds: done, completed: timeline.isFinished,
                            startedAt: timeline.originalStart, recorded: record || (smoke && done >= Self.minimumRecordedSeconds))
        if !legs.isEmpty { legs[legs.count - 1].end = max(end, legs[legs.count - 1].start) }
        isRunning = false
        isPaused = false
        UIApplication.shared.isIdleTimerDisabled = false
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: notificationIDs)
        let ending = activity
        activity = nil
        // Everything the save needs is copied now: a new session may start while the system calls below wait.
        let finished = (legs: legs, timeline: timeline, name: sessionName)
        log.record("player", "stop", "elapsed \(Int(done)) s, save=\(record)")
        await ending?.end(nil, dismissalPolicy: .immediate)
        if record {
            let ok = await saveWorkout(legs: finished.legs, timeline: finished.timeline, name: finished.name)
            // Only for the session that was just saved: a new start may already have cleared the result.
            if lastResult?.startedAt == finished.timeline.originalStart { lastResult?.saved = ok }
        }
    }

    /// Called on foreground: rebuild state from the wall clock (spec annex G, player suspended mid session).
    func resyncAfterForeground() {
        guard isRunning, !isPaused else { return }
        log.record("player", "foreground resync", "in process state was step \(stepIndex + 1)", pass: true)
        tick()
    }

    private var notificationIDs: [String] { steps.indices.map { notificationPrefix + "\($0)" } }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        now = Date()
        guard isRunning, !isPaused else { return }
        let crossed = timeline.advance(to: now)
        guard !crossed.isEmpty else { return }
        // Report every boundary we crossed, so a suspension shows up as one late batch.
        for c in crossed {
            let lateBy = now.timeIntervalSince(c.boundary)
            let state = UIApplication.shared.applicationState == .active ? "foreground" : "background"
            log.record("player", "in process cue \(c.index + 1)", String(format: "late by %.1f s, app %@", lateBy, state), pass: lateBy < 2)
            // A sport change is stamped at the boundary actually crossed, even if the app was suspended past several.
            noteStepEntered(c.index + 1, at: c.boundary)
        }
        stepIndex = timeline.stepIndex
        if timeline.isFinished {
            speak("Session complete.")
            let save = !smoke
            Task { await stop(save: save) }
            return
        }
        let step = steps[stepIndex]
        speak("\(step.spokenName), \(spoken(step.seconds))\(step.target.map { ", \($0)" } ?? "").")
        updateLiveActivity()
    }

    private func configureAudio() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true)
            log.record("player", "audio session", "playback, spokenAudio, duckOthers: active")
        } catch {
            log.record("player", "audio session", "error \(error)", pass: false)
        }
    }

    private func speak(_ text: String) {
        guard voiceOn else { return }
        let u = AVSpeechUtterance(string: text)
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        speech.speak(u)
    }

    private func spoken(_ seconds: TimeInterval) -> String {
        seconds >= 60 ? "\(Int(seconds / 60)) minutes" : "\(Int(seconds)) seconds"
    }

    /// Replaces every pending boundary notification with the current timeline's. Stands down as soon as a newer
    /// action (pause, skip, stop) has taken over, so a slow run can never put back what that action removed.
    private func rescheduleNotifications() async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: notificationIDs)
        guard notificationsAllowed, !smoke, isRunning, !isPaused else { return }
        let mine = epoch
        let boundaries = timeline.boundaries
        let from = timeline.stepIndex
        let current = Date()
        var scheduled = 0
        for i in from..<boundaries.count {
            let content = UNMutableNotificationContent()
            if i + 1 < steps.count {
                content.title = steps[i + 1].spokenName
                content.body = "\(spoken(steps[i + 1].seconds))."
            } else {
                content.title = "Session complete"
                content.body = sessionName
            }
            content.sound = .default
            let interval = max(1, boundaries[i].timeIntervalSince(current))
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            let id = notificationPrefix + "\(i)"
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            guard epoch == mine else {
                // The newer action removed the pending set before this request landed. Take this one back too.
                if !isRunning || isPaused { center.removePendingNotificationRequests(withIdentifiers: [id]) }
                return
            }
            scheduled += 1
        }
        let pending = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix(notificationPrefix) }.count
        guard epoch == mine else { return }
        log.record("player", "boundary notifications scheduled", "\(pending) of \(scheduled)", pass: pending == scheduled)
    }

    private func currentState() -> PlayerActivityAttributes.ContentState {
        let i = min(stepIndex, steps.count - 1)
        // The interval is built by the timeline, which never hands out a start after the end.
        let interval = timeline.stepInterval
        return .init(stepName: steps[i].name, stepIndex: i, stepCount: steps.count, stepStart: interval.lowerBound, stepEnd: interval.upperBound)
    }

    private func startLiveActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            log.record("player", "live activity", "disabled in Settings or unsupported", pass: false)
            return
        }
        do {
            activity = try Activity.request(
                attributes: PlayerActivityAttributes(sessionName: sessionName),
                content: ActivityContent(state: currentState(), staleDate: timeline.sessionEnd))
            log.record("player", "live activity", "started", pass: true)
        } catch {
            log.record("player", "live activity", "error \(error)", pass: false)
        }
    }

    private func updateLiveActivity() {
        guard let activity else { return }
        let state = currentState()
        let stale = timeline.sessionEnd
        Task { await activity.update(ActivityContent(state: state, staleDate: stale)) }
    }

    /// Closes the open leg and opens a new one when the step just entered is a different sport.
    private func noteStepEntered(_ index: Int, at date: Date) {
        guard steps.indices.contains(index), let last = legs.last, last.sport != steps[index].sport else { return }
        legs[legs.count - 1].end = max(date, last.start)
        legs.append(Leg(sport: steps[index].sport, start: max(date, last.start), end: nil))
    }

    private func configuration(for sport: Sport) -> HKWorkoutConfiguration {
        let config = HKWorkoutConfiguration()
        switch sport {
        case .swim:
            config.activityType = .swimming
            config.locationType = .indoor
            config.swimmingLocationType = .pool
        case .bike:
            // The phone player is the trainer experience; an outdoor ride runs on the watch.
            config.activityType = .cycling
            config.locationType = .indoor
        case .run:
            config.activityType = .running
            config.locationType = .outdoor
        }
        return config
    }

    /// Spec annex E: save with HKWorkoutBuilder, duration only, never fabricated energy, distance or heart rate.
    /// One workout per contiguous leg of one sport, split where the player actually crossed (a brick is a ride, then a run).
    /// Every pause inside a leg is written as a pause and resume event, so the workout's duration is active time only.
    /// Returns true when every leg was saved.
    private func saveWorkout(legs: [Leg], timeline: PlayerTimeline, name sessionName: String) async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else {
            log.record("player", "save workout", "Health unavailable", pass: false)
            return false
        }
        let toSave = legs.compactMap { leg -> (sport: Sport, start: Date, end: Date)? in
            guard let end = leg.end, end > leg.start else { return nil }
            return (leg.sport, leg.start, end)
        }
        guard !toSave.isEmpty else {
            log.record("player", "save workout", "no time recorded", pass: false)
            return false
        }
        var allSaved = true
        do {
            try await health.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
            for leg in toSave {
                let builder = HKWorkoutBuilder(healthStore: health, configuration: configuration(for: leg.sport), device: .local())
                try await builder.beginCollection(at: leg.start)
                try await builder.addMetadata(["TriSpikeSession": sessionName])
                let events = Self.pauseEvents(timeline.pauses(within: leg.start, leg.end))
                if !events.isEmpty { try await builder.addWorkoutEvents(events) }
                try await builder.endCollection(at: leg.end)
                let workout = try await builder.finishWorkout()
                if workout == nil { allSaved = false }
                log.record("player", "save workout", workout.map { "\(leg.sport.rawValue) saved \(Int($0.duration)) s, source \($0.sourceRevision.source.name)" } ?? "\(leg.sport.rawValue) finishWorkout returned nil", pass: workout != nil)
            }
        } catch {
            log.record("player", "save workout", "error \(error)", pass: false)
            return false
        }
        return allSaved
    }

    /// A pause and a resume event for each pause, in time order.
    nonisolated static func pauseEvents(_ pauses: [DateInterval]) -> [HKWorkoutEvent] {
        pauses.sorted { $0.start < $1.start }.flatMap { p in
            [HKWorkoutEvent(type: .pause, dateInterval: DateInterval(start: p.start, duration: 0), metadata: nil),
             HKWorkoutEvent(type: .resume, dateInterval: DateInterval(start: p.end, duration: 0), metadata: nil)]
        }
    }
}
