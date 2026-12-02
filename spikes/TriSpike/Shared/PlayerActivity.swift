import ActivityKit
import Foundation

/// Live Activity state for the phone interval player (spec annex E, background behavior item 5).
/// The countdown is rendered by the system from `stepEnd`, so it stays correct while the app is suspended.
struct PlayerActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var stepName: String
        var stepIndex: Int
        var stepCount: Int
        var stepStart: Date
        var stepEnd: Date
        /// What to hold in this step, as the player shows it ("7:15 to 8:00 per km"). Nil when the step has none.
        var target: String? = nil
        /// The step after this one. Nil on the last step.
        var nextName: String? = nil
        /// "rep 3 of 8" inside a repeat set. Nil outside one.
        var repLabel: String? = nil
        /// The step's sport ("swim", "bike", "run"), for its symbol and colour.
        var sportRaw: String = "run"
        var isPaused: Bool = false
        /// When the pause began, so the countdown stands still on the Lock Screen.
        var pausedAt: Date? = nil
        /// How much of the whole session is done, 0 to 1.
        var progress: Double = 0

        /// The countdown range for `Text(timerInterval:)`. A range whose start is after its end is a runtime trap,
        /// so the start is held at or before the end whatever state arrives.
        var countdown: ClosedRange<Date> { min(stepStart, stepEnd)...stepEnd }
    }

    var sessionName: String
}
