import Foundation

/// The phone player's clock, as plain values: where each step ends, which step is current, when it began, and every
/// pause. No timers, no system calls and no `Date()` inside, so the timing rules can be tested with made up dates.
/// PhonePlayer owns one of these and feeds it the wall clock.
struct PlayerTimeline: Equatable {
    /// One step boundary the wall clock passed: the step that ended and when it was due to end.
    struct Crossing: Equatable {
        var index: Int
        var boundary: Date
    }

    let durations: [TimeInterval]
    /// The real start. It never moves.
    let originalStart: Date
    /// Wall clock end of every step. Entries before the current step are in the past (or equal to the moment of a skip).
    private(set) var boundaries: [Date]
    private(set) var stepIndex = 0
    /// When the current step actually began. Shifted forward by pauses, so `stepStart...stepEnd` always spans the step's length.
    private(set) var stepStart: Date
    /// The start shifted by skips, so `elapsed` follows the plan: skipping ahead counts the skipped steps as passed.
    private(set) var planStart: Date
    private(set) var pausedAt: Date?
    private(set) var pausedTotal: TimeInterval = 0
    /// Every finished pause, for the Health workout events.
    private(set) var pauses: [DateInterval] = []

    init(durations: [TimeInterval], start: Date) {
        self.durations = durations
        originalStart = start
        planStart = start
        stepStart = start
        var t = start
        boundaries = durations.map { d in
            t = t.addingTimeInterval(max(0, d))
            return t
        }
    }

    var stepCount: Int { durations.count }
    var totalSeconds: TimeInterval { durations.reduce(0, +) }
    var isPaused: Bool { pausedAt != nil }
    var isFinished: Bool { stepIndex >= durations.count }
    /// When the last step is due to end.
    var sessionEnd: Date { boundaries.last ?? originalStart }
    /// End of the current step. The session end once every step is done.
    var stepEnd: Date { boundaries.indices.contains(stepIndex) ? boundaries[stepIndex] : sessionEnd }

    /// The current step as an interval that is never inverted, for the Live Activity countdown.
    var stepInterval: ClosedRange<Date> { min(stepStart, stepEnd)...stepEnd }

    /// Seconds of session time completed, excluding paused time. Follows the plan after a skip.
    func elapsed(at now: Date) -> TimeInterval {
        let reference = pausedAt ?? now
        return max(0, min(totalSeconds, reference.timeIntervalSince(planStart) - pausedTotal))
    }

    func stepRemaining(at now: Date) -> TimeInterval {
        guard !isFinished else { return 0 }
        return max(0, stepEnd.timeIntervalSince(pausedAt ?? now))
    }

    /// The moment the session stops counting: now, the start of an open pause, or the planned end, whichever is first.
    func endDate(at now: Date) -> Date { max(originalStart, min(pausedAt ?? now, sessionEnd)) }

    /// Active time from the real start to `end`: wall clock minus every pause. Skipped steps are not counted as done.
    func activeSeconds(until end: Date) -> TimeInterval {
        max(0, end.timeIntervalSince(originalStart) - pausedTotal)
    }

    mutating func pause(at now: Date) {
        guard pausedAt == nil, !isFinished else { return }
        pausedAt = now
    }

    /// Ends the open pause. Every boundary still ahead moves later by the length of the pause.
    mutating func resume(at now: Date) {
        guard let p = pausedAt else { return }
        let gap = max(0, now.timeIntervalSince(p))
        pausedTotal += gap
        if gap > 0 { pauses.append(DateInterval(start: p, duration: gap)) }
        for i in boundaries.indices where i >= stepIndex { boundaries[i] = boundaries[i].addingTimeInterval(gap) }
        stepStart = stepStart.addingTimeInterval(gap)
        pausedAt = nil
    }

    /// Jumps to another step, which starts fresh. While paused it starts fresh from the moment of the pause,
    /// and resuming moves it on by the length of the pause like every other step.
    /// Returns false when the target is not a step.
    @discardableResult
    mutating func skip(to target: Int, at now: Date) -> Bool {
        guard durations.indices.contains(target) else { return false }
        let reference = pausedAt ?? now
        let before = durations[..<target].reduce(0, +)
        planStart = reference.addingTimeInterval(-before - pausedTotal)
        // Steps before the target end at the skip itself, so no stale boundary is left in the future.
        var t = reference
        for i in boundaries.indices {
            if i < target {
                boundaries[i] = min(boundaries[i], reference)
            } else {
                t = t.addingTimeInterval(max(0, durations[i]))
                boundaries[i] = t
            }
        }
        stepIndex = target
        stepStart = reference
        return true
    }

    /// Moves to the step the wall clock says is current and reports every boundary passed on the way.
    /// Only looks from the current step forward, so the player can never fall back to an earlier step. Does nothing while paused.
    mutating func advance(to now: Date) -> [Crossing] {
        guard pausedAt == nil, !isFinished else { return [] }
        let newIndex = (stepIndex..<boundaries.count).first { boundaries[$0] > now } ?? boundaries.count
        guard newIndex > stepIndex else { return [] }
        let crossed = (stepIndex..<newIndex).map { Crossing(index: $0, boundary: boundaries[$0]) }
        stepIndex = newIndex
        stepStart = boundaries[newIndex - 1]
        return crossed
    }

    /// The pauses that fall inside a leg, clipped to it, for the Health pause and resume events.
    func pauses(within start: Date, _ end: Date) -> [DateInterval] {
        guard end > start else { return [] }
        return pauses.compactMap { p in
            let s = max(p.start, start), e = min(p.end, end)
            return e > s ? DateInterval(start: s, end: e) : nil
        }
    }
}
