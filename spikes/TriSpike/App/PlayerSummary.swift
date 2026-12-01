import Foundation

/// The short count before a session starts, as plain values: when it began and how long it runs.
struct ReadyCountdown: Equatable {
    static let length = 5

    var began: Date
    var seconds: Int = ReadyCountdown.length

    /// The number on screen: 5, 4, 3, 2, 1 and then 0 once the session should start. Never above the full count.
    func remaining(at now: Date) -> Int {
        let left = Double(seconds) - now.timeIntervalSince(began)
        return min(seconds, max(0, Int(left.rounded(.up))))
    }

    func isDue(at now: Date) -> Bool { remaining(at: now) == 0 }
}

/// Whether the ready screen may still start the session. Once the athlete closed it (Not now, or the cross) nothing
/// starts, even though the count keeps running for the moment the screen takes to slide away.
enum ReadyGate {
    static func mayStart(started: Bool, leaving: Bool) -> Bool { !started && !leaving }
    static func keepsCounting(started: Bool, leaving: Bool) -> Bool { mayStart(started: started, leaving: leaving) }
}

/// What the finish panel says, worked out from the player's result. Only what happened is claimed: whether every
/// step was done, whether the time counted, and whether Health has the workout.
struct PlayerSummary: Equatable {
    enum Outcome: Equatable { case finished, endedEarly, notRecorded }

    var outcome: Outcome
    var title: String
    var symbol: String
    /// One sentence under the title.
    var detail: String
    /// Time done as the big number, with its unit.
    var doneValue: String
    var doneUnit: String
    var plannedMinutes: Int
    /// "Saved to Health.", "Saving to Health.", "Not saved to Health." or nil when nothing was meant to be saved.
    var healthLine: String?
    /// Said when the plan marks the session done.
    var planLine: String?

    init(_ r: PhonePlayer.Result) {
        let counts = r.recorded && r.seconds >= PhonePlayer.minimumRecordedSeconds
        if !counts {
            outcome = .notRecorded
            title = "Nothing recorded"
            symbol = "xmark.circle"
            detail = r.seconds < PhonePlayer.minimumRecordedSeconds
                ? "Stopped in the first minute. Nothing was saved and your plan is unchanged."
                : "Ended without saving. Your plan is unchanged."
        } else if r.completed {
            outcome = .finished
            title = "Session complete"
            symbol = "checkmark.circle.fill"
            detail = r.stepCount > 1 ? "You did all \(r.stepCount) steps." : "You did the whole session."
        } else {
            outcome = .endedEarly
            title = "Ended early"
            symbol = "checkmark.circle"
            detail = r.stepCount > 0
                ? "You stopped in step \(max(1, r.stepsReached)) of \(r.stepCount). The time you did still counts."
                : "The time you did still counts."
        }
        if r.seconds < 60 {
            doneValue = "\(Int(r.seconds.rounded(.down)))"
            doneUnit = "sec"
        } else {
            doneValue = "\(Int((r.seconds / 60).rounded()))"
            doneUnit = "min"
        }
        plannedMinutes = Int((r.plannedSeconds / 60).rounded())
        if !counts {
            healthLine = nil
        } else if r.saving {
            healthLine = "Saving to Health."
        } else {
            healthLine = r.saved ? "Saved to Health." : "Not saved to Health."
        }
        planLine = counts && r.engineID != nil ? "Marked done on your plan." : nil
    }

    /// The whole panel as one sentence for VoiceOver.
    var spoken: String {
        let unit = doneUnit == "min" ? "minutes" : "seconds"
        return ([title + ".", detail, "\(doneValue) \(unit) done of \(plannedMinutes) planned."] + [healthLine, planLine].compactMap { $0 })
            .joined(separator: " ")
    }
}
