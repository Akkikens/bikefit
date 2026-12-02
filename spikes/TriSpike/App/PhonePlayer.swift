import ActivityKit
import AVFoundation
import Foundation
import HealthKit
import UIKit
import UserNotifications

/// The step boundary notifications as the player uses them. The real one is the system notification center; tests
/// pass their own, so a pause, skip or stop can land while a request is still on its way and the result can be checked.
@MainActor
protocol BoundaryScheduling: AnyObject {
    /// Shows the notification prompt the first time. False when the athlete said no.
    func requestAuthorization() async -> Bool
    /// One notification, `seconds` from now.
    func add(id: String, title: String, body: String, after seconds: TimeInterval) async
    func remove(ids: [String])
    func pendingIDs() async -> [String]
}

/// The system notification center.
@MainActor
final class SystemBoundaryScheduler: BoundaryScheduling {
    private var center: UNUserNotificationCenter { .current() }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func add(id: String, title: String, body: String, after seconds: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        // A screenshot run passes -mutePlayer: the notification arrives without a sound.
        if !LaunchArgs.hasFlag("-mutePlayer") { content.sound = .default }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func remove(ids: [String]) { center.removePendingNotificationRequests(withIdentifiers: ids) }

    func pendingIDs() async -> [String] { await center.pendingNotificationRequests().map(\.identifier) }
}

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
        /// What the plan asked for, in seconds.
        var plannedSeconds: TimeInterval = 0
        /// How many steps the session had, and the step the athlete was in when it ended (all of them when it finished).
        var stepCount: Int = 0
        var stepsReached: Int = 0
        /// True while the workout is on its way to Health. `saved` is only final once this is false.
        var saving: Bool = false
    }

    /// Everything a save to Health needs, copied at the moment of the stop.
    struct FinishedSession {
        var name: String
        var engineID: String?
        var legs: [Leg]
        var timeline: PlayerTimeline
    }

    /// A run shorter than this is treated as an accidental start: not saved to Health, not marked done.
    static let minimumRecordedSeconds: TimeInterval = 60

    /// A contiguous run of steps in one sport, with the wall clock interval the player actually spent in it.
    struct Leg: Equatable {
        var sport: Sport
        var start: Date
        var end: Date?
    }

    @Published private(set) var isRunning = false
    @Published private(set) var isPaused = false
    @Published private(set) var stepIndex = 0
    @Published private(set) var steps: [Step] = []
    @Published private(set) var now = Date()
    /// Voice cues start on, except in a screenshot run that passes -mutePlayer.
    @Published var voiceOn = !LaunchArgs.hasFlag("-mutePlayer")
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
    private let scheduler: BoundaryScheduling
    /// Saves a finished session and says whether it reached Health. Nil saves to Health.
    private let saver: ((FinishedSession) async -> Bool)?
    /// False in tests: no audio session, no speech, no Live Activity and the idle timer is left alone.
    private let systemEffects: Bool
    /// The wall clock. Tests pass their own so a minute can pass without waiting for one.
    private let clock: () -> Date
    private var notificationsAllowed = false
    /// Goes up on every start, pause, resume, skip and stop. Work that waits on the system (notification scheduling)
    /// checks it afterwards and stands down when a newer action has taken over.
    private var epoch = 0
    private var log: SpikeLog { SpikeLog.shared }

    init(scheduler: BoundaryScheduling? = nil, saver: ((FinishedSession) async -> Bool)? = nil, systemEffects: Bool = true,
         clock: @escaping () -> Date = { Date() }) {
        self.clock = clock
        self.scheduler = scheduler ?? SystemBoundaryScheduler()
        self.saver = saver
        self.systemEffects = systemEffects
    }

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
        return timeline.activeSeconds(until: timeline.endDate(at: clock()))
    }

    func start(name: String, sport: Sport, steps: [Step], engineID: String? = nil, smoke: Bool = false) async {
        guard !isRunning, !steps.isEmpty else { return }
        self.engineID = engineID
        self.smoke = smoke
        sessionName = name
        self.sport = sport
        self.steps = steps
        lastResult = nil
        let startDate = clock()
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
        if systemEffects {
            configureAudio()
            startLiveActivity()
            UIApplication.shared.isIdleTimerDisabled = true
        }
        speak("\(name). \(steps[0].spokenName), \(spoken(steps[0].seconds)).")
        startTicker()

        if smoke {
            log.record("player", "boundary notifications", "skipped in smoke mode")
        } else {
            let allowed = await scheduler.requestAuthorization()
            // This session may have been stopped, and another started, while the prompt was up. That one does its
            // own sweep and scheduling: sweeping here would take away the notifications it has already placed.
            guard isRunning, timeline.originalStart == startDate else {
                notificationsAllowed = allowed
                return
            }
            // Anything a run that was killed mid session left behind goes first. What this run placed itself (a skip
            // tapped during the wait, when an earlier session already had permission) is not stale and is replaced
            // by the scheduling below.
            let found = await scheduler.pendingIDs()
            guard isRunning, timeline.originalStart == startDate else {
                notificationsAllowed = allowed
                return
            }
            let stale = found.filter { $0.hasPrefix(notificationPrefix) && !issued.contains($0) }
            if !stale.isEmpty { scheduler.remove(ids: stale) }
            notificationsAllowed = allowed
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
        timeline.pause(at: clock())
        isPaused = true
        ticker?.invalidate()
        removeBoundaryNotifications()
        speak("Paused.")
        log.record("player", "pause", "at step \(stepIndex + 1)")
        updateLiveActivity()
    }

    func resume() async {
        guard isRunning, isPaused, let p = timeline.pausedAt else { return }
        epoch += 1
        let current = clock()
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
        let current = clock()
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
        // Catch up with the clock first. A stop can arrive before the ticker noticed a boundary (the app was just
        // woken, or the tap landed between two ticks): the step, the sport of each leg and whether every step was
        // done must come from the time that passed, not from the last tick.
        if !isPaused {
            for c in timeline.advance(to: clock()) { noteStepEntered(c.index + 1, at: c.boundary) }
            stepIndex = timeline.stepIndex
        }
        let end = timeline.endDate(at: clock())
        let done = timeline.activeSeconds(until: end)
        // A run inside the first minute is an accidental start: nothing is saved and nothing is marked done.
        let record = save && done >= Self.minimumRecordedSeconds
        // Published before isRunning flips, so Today already has the result when the player dismisses.
        lastResult = Result(name: sessionName, engineID: engineID, seconds: done, completed: timeline.isFinished,
                            startedAt: timeline.originalStart, recorded: record || (smoke && done >= Self.minimumRecordedSeconds),
                            plannedSeconds: totalSeconds, stepCount: steps.count,
                            stepsReached: min(steps.count, timeline.stepIndex + 1), saving: record)
        if !legs.isEmpty { legs[legs.count - 1].end = max(end, legs[legs.count - 1].start) }
        isRunning = false
        isPaused = false
        if systemEffects { UIApplication.shared.isIdleTimerDisabled = false }
        removeBoundaryNotifications()
        let ending = activity
        activity = nil
        // Everything the save needs is copied now: a new session may start while the system calls below wait.
        let finished = FinishedSession(name: sessionName, engineID: engineID, legs: legs, timeline: timeline)
        log.record("player", "stop", "elapsed \(Int(done)) s, save=\(record)")
        await ending?.end(nil, dismissalPolicy: .immediate)
        if record {
            let ok: Bool
            if let saver { ok = await saver(finished) } else { ok = await saveWorkout(finished) }
            // Only for the session that was just saved: a new start may already have cleared the result.
            if lastResult?.startedAt == finished.timeline.originalStart {
                lastResult?.saved = ok
                lastResult?.saving = false
            }
        }
    }

    /// Called on foreground: rebuild state from the wall clock (spec annex G, player suspended mid session).
    func resyncAfterForeground() {
        guard isRunning, !isPaused else { return }
        log.record("player", "foreground resync", "in process state was step \(stepIndex + 1)", pass: true)
        tick()
    }

    /// Every boundary notification handed to the system and not yet taken back. Each scheduling run names its
    /// requests after its own epoch, so a request from an older run that lands late can never replace a newer one's.
    private var issued: Set<String> = []

    private func removeBoundaryNotifications() {
        guard !issued.isEmpty else { return }
        scheduler.remove(ids: Array(issued))
        issued.removeAll()
    }

    private func startTicker() {
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
    }

    private func tick() {
        now = clock()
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
        // A muted screenshot run never takes the audio session, so other audio on the Mac is left alone.
        guard !LaunchArgs.hasFlag("-mutePlayer") else { return }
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
        guard voiceOn, systemEffects else { return }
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
        removeBoundaryNotifications()
        guard notificationsAllowed, !smoke, isRunning, !isPaused else { return }
        let mine = epoch
        let boundaries = timeline.boundaries
        let from = timeline.stepIndex
        let current = clock()
        var scheduled = 0
        for i in from..<boundaries.count {
            let title: String, body: String
            if i + 1 < steps.count {
                title = steps[i + 1].spokenName
                body = "\(spoken(steps[i + 1].seconds))."
            } else {
                title = "Session complete"
                body = sessionName
            }
            let id = notificationPrefix + "\(mine).\(i)"
            issued.insert(id)
            await scheduler.add(id: id, title: title, body: body, after: max(1, boundaries[i].timeIntervalSince(current)))
            guard epoch == mine else {
                // The newer action removed the pending set before this request landed. Take this one back too:
                // it belongs to a run that is over, and the newer run schedules its own under its own names.
                scheduler.remove(ids: [id])
                issued.remove(id)
                return
            }
            scheduled += 1
        }
        let pending = await scheduler.pendingIDs().filter { $0.hasPrefix(notificationPrefix) }.count
        guard epoch == mine else { return }
        log.record("player", "boundary notifications scheduled", "\(pending) of \(scheduled)", pass: pending == scheduled)
    }

    private func currentState() -> PlayerActivityAttributes.ContentState {
        let i = min(stepIndex, steps.count - 1)
        // The interval is built by the timeline, which never hands out a start after the end.
        let interval = timeline.stepInterval
        let step = steps[i]
        // A cue reads "Threshold, rep 2 of 2": what follows the name is the rep line.
        let rep = step.cue.flatMap { $0.hasPrefix(step.name + ", ") ? String($0.dropFirst(step.name.count + 2)) : nil }
        let total = totalSeconds
        return .init(stepName: step.name, stepIndex: i, stepCount: steps.count, stepStart: interval.lowerBound, stepEnd: interval.upperBound,
                     target: step.target, nextName: steps.indices.contains(i + 1) ? steps[i + 1].name : nil, repLabel: rep,
                     sportRaw: step.sport.rawValue, isPaused: isPaused, pausedAt: isPaused ? timeline.pausedAt : nil,
                     progress: total > 0 ? min(1, max(0, timeline.elapsed(at: clock()) / total)) : 0)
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
    private func saveWorkout(_ finished: FinishedSession) async -> Bool {
        let legs = finished.legs, timeline = finished.timeline, sessionName = finished.name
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
                var metadata: [String: Any] = [WorkoutMatch.nameKey: sessionName]
                if let id = finished.engineID { metadata[WorkoutMatch.sessionIDKey] = id }
                try await builder.addMetadata(metadata)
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
