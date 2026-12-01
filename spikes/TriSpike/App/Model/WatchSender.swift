import Foundation
import SwiftUI
import WorkoutKit

/// What the system said when asked whether TriSpike may put workouts on the watch.
enum WatchAuthorization: Equatable { case authorized, denied, restricted, notDetermined }

/// The part of WorkoutKit that sending uses, so the rules can be tested without a watch.
protocol WatchScheduling {
    var isSupported: Bool { get }
    func currentAuthorization() async -> WatchAuthorization
    func requestAuthorization() async -> WatchAuthorization
    /// The ids of every workout plan TriSpike has on the watch's schedule right now.
    func scheduledPlanIDs() async -> Set<UUID>
    func schedule(_ plan: WorkoutPlan, at date: DateComponents) async
    func removeScheduled(ids: Set<UUID>) async
}

/// The real scheduler: WorkoutKit's WorkoutScheduler, which syncs scheduled workouts to the Workout app on Apple Watch.
struct SystemWatchScheduler: WatchScheduling {
    var isSupported: Bool { WorkoutScheduler.isSupported }

    private static func map(_ state: WorkoutScheduler.AuthorizationState) -> WatchAuthorization {
        switch state {
        case .authorized: return .authorized
        case .denied: return .denied
        case .restricted: return .restricted
        case .notDetermined: return .notDetermined
        @unknown default: return .notDetermined
        }
    }

    func currentAuthorization() async -> WatchAuthorization { Self.map(await WorkoutScheduler.shared.authorizationState) }
    func requestAuthorization() async -> WatchAuthorization { Self.map(await WorkoutScheduler.shared.requestAuthorization()) }
    func scheduledPlanIDs() async -> Set<UUID> { Set(await WorkoutScheduler.shared.scheduledWorkouts.map(\.plan.id)) }
    func schedule(_ plan: WorkoutPlan, at date: DateComponents) async { await WorkoutScheduler.shared.schedule(plan, at: date) }
    func removeScheduled(ids: Set<UUID>) async {
        for scheduled in await WorkoutScheduler.shared.scheduledWorkouts where ids.contains(scheduled.plan.id) {
            await WorkoutScheduler.shared.remove(scheduled.plan, at: scheduled.date)
        }
    }
}

/// Where a send stands. `sent` is only ever set after the schedule was read back and holds the workout.
enum WatchSendState: Equatable {
    case idle
    case sending
    /// On the watch's schedule for this day.
    case sent(Date)
    case failed(String)
}

/// Plain rules for sending, kept apart from the system calls.
enum WatchSendRules {
    static let unsupported = "This phone cannot send workouts to an Apple Watch. Start on your phone instead."
    static let noPlan = "This session cannot be sent to a watch. Start it on your phone instead."
    static let notReachable = "Could not reach an Apple Watch. Check that one is paired with this phone, then try again. You can also start on your phone."
    static let notAllowed = "TriSpike is not allowed to send workouts to your watch. Allow it in the Settings app under TriSpike, or start on your phone."
    static let notTaken = "Your watch did not take the workout. Try again, or start on your phone."

    static func message(for authorization: WatchAuthorization) -> String? {
        switch authorization {
        case .authorized: return nil
        case .denied, .restricted: return notAllowed
        case .notDetermined: return notReachable
        }
    }

    /// The day a session goes on the watch: its own day, or today when that day has passed.
    static func day(for scheduled: Date, now: Date, calendar: Calendar) -> Date {
        max(calendar.startOfDay(for: scheduled), calendar.startOfDay(for: now))
    }

    /// The date and time handed to the scheduler: the preferred time of day on that day, or the next minute when
    /// that time has already passed today, so a workout is never scheduled in the past.
    static func components(for scheduled: Date, preferredMinutes: Int = 6 * 60, now: Date, calendar: Calendar) -> DateComponents {
        let day = day(for: scheduled, now: now, calendar: calendar)
        let preferred = calendar.date(byAdding: .minute, value: preferredMinutes, to: day) ?? day
        let soon = calendar.date(byAdding: .minute, value: 1, to: now) ?? now
        let when = preferred > now ? preferred : soon
        return calendar.dateComponents([.year, .month, .day, .hour, .minute], from: when)
    }

    /// "today", "tomorrow" or the weekday, for the line under the button.
    static func dayPhrase(_ day: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(day, inSameDayAs: tomorrow) { return "tomorrow" }
        return day.formatted(.dateTime.weekday(.wide))
    }
}

/// Sends sessions to Apple Watch and remembers the outcome per session. The confirmation shown to the athlete comes
/// from reading the schedule back, never from the tap alone.
@MainActor
final class WatchSender: ObservableObject {
    static let shared = WatchSender()

    @Published private(set) var states: [String: WatchSendState] = [:]
    private let scheduler: WatchScheduling
    private let calendar: Calendar
    private let clock: () -> Date

    init(scheduler: WatchScheduling = SystemWatchScheduler(), calendar: Calendar = .current, clock: @escaping () -> Date = Date.init) {
        self.scheduler = scheduler
        self.calendar = calendar
        self.clock = clock
    }

    func state(for key: String) -> WatchSendState { states[key] ?? .idle }

    /// Schedules the plans for the session's day and confirms by reading the schedule back.
    /// Sending again replaces the earlier copy instead of adding a second one.
    func send(key: String, plans: [WorkoutPlan], scheduledFor: Date, preferredMinutes: Int = 6 * 60) async {
        guard state(for: key) != .sending else { return }
        guard !plans.isEmpty else { states[key] = .failed(WatchSendRules.noPlan); return }
        guard scheduler.isSupported else { states[key] = .failed(WatchSendRules.unsupported); return }
        states[key] = .sending
        let authorization = await scheduler.requestAuthorization()
        if let message = WatchSendRules.message(for: authorization) {
            states[key] = .failed(message)
            return
        }
        let ids = Set(plans.map(\.id))
        await scheduler.removeScheduled(ids: ids)
        let now = clock()
        let when = WatchSendRules.components(for: scheduledFor, preferredMinutes: preferredMinutes, now: now, calendar: calendar)
        for plan in plans { await scheduler.schedule(plan, at: when) }
        let onWatch = await scheduler.scheduledPlanIDs()
        states[key] = ids.isSubset(of: onWatch)
            ? .sent(WatchSendRules.day(for: scheduledFor, now: now, calendar: calendar))
            : .failed(WatchSendRules.notTaken)
    }

    /// After a relaunch: shows "on your watch" again when the schedule still holds the session. Never prompts.
    func refresh(key: String, planIDs: Set<UUID>, scheduledFor: Date) async {
        guard state(for: key) == .idle, !planIDs.isEmpty, scheduler.isSupported else { return }
        guard await scheduler.currentAuthorization() == .authorized else { return }
        let onWatch = await scheduler.scheduledPlanIDs()
        guard state(for: key) == .idle, planIDs.isSubset(of: onWatch) else { return }
        states[key] = .sent(WatchSendRules.day(for: scheduledFor, now: clock(), calendar: calendar))
    }

    /// Forgets every outcome (Delete everything, Redo setup). The watch's own schedule is cleared separately.
    func reset() { states = [:] }

    /// Takes every TriSpike workout off the watch's schedule, when access was already given. Never prompts.
    func removeEverythingFromWatch() async {
        reset()
        guard scheduler.isSupported, await scheduler.currentAuthorization() == .authorized else { return }
        await scheduler.removeScheduled(ids: await scheduler.scheduledPlanIDs())
    }
}

/// The watch half of the action row: the button, then what really happened.
struct WatchSendControl: View {
    var key: String
    var title: String
    var scheduledFor: Date
    var preferredMinutes: Int = 6 * 60
    var plans: () -> [WorkoutPlan]
    @ObservedObject private var sender = WatchSender.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var state: WatchSendState { sender.state(for: key) }
    private var isSent: Bool { if case .sent = state { return true } else { return false } }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            switch state {
            case .idle:
                sendButton(title)
            case .sending:
                HStack(spacing: BL.Space.s) {
                    ProgressView()
                    Text("Sending to your watch").font(.subheadline.weight(.medium)).foregroundStyle(BL.textPrimary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .accessibilityElement(children: .combine)
            case .sent(let day):
                VStack(alignment: .leading, spacing: 4) {
                    Label("On your watch for \(WatchSendRules.dayPhrase(day, now: Date(), calendar: .current))", systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(BL.success)
                    Text("Open the Workout app on your watch to start it.")
                        .font(.footnote)
                        .foregroundStyle(BL.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(BL.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                Button { send() } label: { Label("Try again", systemImage: "applewatch") }
                    .buttonStyle(SecondaryButtonStyle())
            }
        }
        .animation(Motion(reduce: reduceMotion).animation(.easeOut(duration: 0.2)), value: state)
        .sensoryFeedback(.success, trigger: isSent) { _, now in now }
        .task(id: key) {
            await sender.refresh(key: key, planIDs: Set(plans().map(\.id)), scheduledFor: scheduledFor)
        }
    }

    private func sendButton(_ text: String) -> some View {
        Button { send() } label: { Label(text, systemImage: "applewatch") }
            .buttonStyle(PrimaryButtonStyle())
    }

    private func send() {
        let list = plans()
        Task { await sender.send(key: key, plans: list, scheduledFor: scheduledFor, preferredMinutes: preferredMinutes) }
    }
}
