import HealthKit
import XCTest
@testable import TriSpike

/// The phone player's timing rules, with made up dates. No test traps: failures are assertions only.
@MainActor
final class PlayerTimelineTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func at(_ seconds: TimeInterval) -> Date { t0.addingTimeInterval(seconds) }
    /// Warm up 300 s, tempo 300 s, easy 120 s, tempo 300 s, easy 120 s, tempo 300 s, easy 120 s, cool down 240 s.
    private var specDurations: [TimeInterval] { PhonePlayer.specTest.map(\.seconds) }

    func testStepsAdvanceAtTheirBoundaries() {
        var t = PlayerTimeline(durations: [10, 20, 30], start: t0)
        XCTAssertEqual(t.boundaries, [at(10), at(30), at(60)])
        XCTAssertTrue(t.advance(to: at(9.9)).isEmpty)
        XCTAssertEqual(t.advance(to: at(10)).map(\.index), [0])
        XCTAssertEqual(t.stepIndex, 1)
        XCTAssertEqual(t.stepStart, at(10))
        XCTAssertEqual(t.stepRemaining(at: at(12)), 18, accuracy: 0.001)
        XCTAssertEqual(t.elapsed(at: at(12)), 12, accuracy: 0.001)
    }

    func testASuspensionReportsEveryBoundaryPassed() {
        var t = PlayerTimeline(durations: [10, 20, 30], start: t0)
        let crossed = t.advance(to: at(45))
        XCTAssertEqual(crossed, [.init(index: 0, boundary: at(10)), .init(index: 1, boundary: at(30))])
        XCTAssertEqual(t.stepIndex, 2)
        XCTAssertEqual(t.stepStart, at(30))
        XCTAssertFalse(t.isFinished)
        XCTAssertEqual(t.advance(to: at(60)).map(\.index), [2])
        XCTAssertTrue(t.isFinished)
        XCTAssertEqual(t.stepRemaining(at: at(61)), 0)
    }

    /// The reported defect: two taps on Next at 10 s into a 300 s warm up land on a 120 s easy step. The old
    /// search found the skipped steps' stale boundaries first and sat on 0:00 until 310 s.
    func testSkippingForwardIntoAShorterStepDoesNotStall() {
        var t = PlayerTimeline(durations: specDurations, start: t0)
        XCTAssertTrue(t.skip(to: 1, at: at(10)))
        XCTAssertTrue(t.skip(to: 2, at: at(10)))
        XCTAssertEqual(t.stepIndex, 2)
        XCTAssertEqual(t.stepEnd, at(130))
        XCTAssertEqual(t.stepRemaining(at: at(10)), 120, accuracy: 0.001)
        // Nothing before the current step is still in the future.
        XCTAssertTrue(t.boundaries[..<2].allSatisfy { $0 <= self.at(10) })
        XCTAssertTrue(t.advance(to: at(129)).isEmpty)
        XCTAssertEqual(t.stepIndex, 2)
        // Easy ends on time and the next tempo gets its full 300 s.
        XCTAssertEqual(t.advance(to: at(130)).map(\.index), [2])
        XCTAssertEqual(t.stepIndex, 3)
        XCTAssertEqual(t.stepStart, at(130))
        XCTAssertEqual(t.stepRemaining(at: at(130)), 300, accuracy: 0.001)
        XCTAssertEqual(t.stepEnd, at(430))
    }

    func testBoundariesStayInOrderAfterAnySkip() {
        var t = PlayerTimeline(durations: specDurations, start: t0)
        t.skip(to: 3, at: at(5))
        t.skip(to: 1, at: at(40))
        t.skip(to: 6, at: at(41))
        XCTAssertEqual(t.boundaries, t.boundaries.sorted())
        XCTAssertEqual(t.stepIndex, 6)
    }

    /// The reported Live Activity trap: skip a 600 s warm up after 60 s into a 300 s step. The old start of the
    /// step was the warm up's planned end (600 s), after the new step's end (360 s).
    func testTheStepIntervalIsNeverInvertedAfterASkip() {
        var t = PlayerTimeline(durations: [600, 300, 120], start: t0)
        t.skip(to: 1, at: at(60))
        XCTAssertEqual(t.stepInterval.lowerBound, at(60))
        XCTAssertEqual(t.stepInterval.upperBound, at(360))
        XCTAssertLessThanOrEqual(t.stepInterval.lowerBound, t.stepInterval.upperBound)
    }

    func testTheLiveActivityCountdownClampsAnInvertedState() {
        let state = PlayerActivityAttributes.ContentState(stepName: "Easy", stepIndex: 1, stepCount: 3, stepStart: at(600), stepEnd: at(360))
        XCTAssertEqual(state.countdown.lowerBound, at(360))
        XCTAssertEqual(state.countdown.upperBound, at(360))
        let normal = PlayerActivityAttributes.ContentState(stepName: "Easy", stepIndex: 1, stepCount: 3, stepStart: at(60), stepEnd: at(360))
        XCTAssertEqual(normal.countdown, at(60)...at(360))
    }

    func testSkippingBackStartsTheStepFresh() {
        var t = PlayerTimeline(durations: [10, 20, 30], start: t0)
        _ = t.advance(to: at(15))
        XCTAssertTrue(t.skip(to: 0, at: at(15)))
        XCTAssertEqual(t.stepIndex, 0)
        XCTAssertEqual(t.stepStart, at(15))
        XCTAssertEqual(t.boundaries, [at(25), at(45), at(75)])
        // Elapsed follows the plan: back at the start of step 1.
        XCTAssertEqual(t.elapsed(at: at(15)), 0, accuracy: 0.001)
        // Active time does not: 15 s were really spent.
        XCTAssertEqual(t.activeSeconds(until: at(15)), 15, accuracy: 0.001)
    }

    func testSkipRefusesATargetThatIsNotAStep() {
        var t = PlayerTimeline(durations: [10, 20], start: t0)
        XCTAssertFalse(t.skip(to: -1, at: at(1)))
        XCTAssertFalse(t.skip(to: 2, at: at(1)))
        XCTAssertEqual(t.stepIndex, 0)
        XCTAssertEqual(t.boundaries, [at(10), at(30)])
    }

    func testPauseHoldsTheClockAndResumeMovesEveryLaterBoundary() {
        var t = PlayerTimeline(durations: [10, 20, 30], start: t0)
        t.pause(at: at(4))
        XCTAssertTrue(t.isPaused)
        XCTAssertEqual(t.stepRemaining(at: at(50)), 6, accuracy: 0.001)
        XCTAssertEqual(t.elapsed(at: at(50)), 4, accuracy: 0.001)
        XCTAssertTrue(t.advance(to: at(50)).isEmpty, "a paused player never advances")
        t.resume(at: at(54))
        XCTAssertEqual(t.boundaries, [at(60), at(80), at(110)])
        XCTAssertEqual(t.pausedTotal, 50, accuracy: 0.001)
        XCTAssertEqual(t.pauses, [DateInterval(start: at(4), duration: 50)])
        XCTAssertEqual(t.stepInterval, at(50)...at(60))
        XCTAssertEqual(t.elapsed(at: at(56)), 6, accuracy: 0.001)
    }

    func testSkippingWhilePausedStartsTheStepWhenThePauseEnds() {
        var t = PlayerTimeline(durations: [300, 120, 300], start: t0)
        t.pause(at: at(30))
        XCTAssertTrue(t.skip(to: 1, at: at(90)))
        XCTAssertEqual(t.stepRemaining(at: at(95)), 120, accuracy: 0.001)
        t.resume(at: at(100))
        XCTAssertEqual(t.stepStart, at(100))
        XCTAssertEqual(t.stepEnd, at(220))
        XCTAssertEqual(t.boundaries[2], at(520))
        XCTAssertTrue(t.advance(to: at(219)).isEmpty)
        XCTAssertEqual(t.advance(to: at(220)).map(\.index), [1])
    }

    func testActiveTimeLeavesOutEveryPause() {
        var t = PlayerTimeline(durations: [3600], start: t0)
        t.pause(at: at(600))
        t.resume(at: at(1500))
        // 40 minutes of work with a 15 minute pause in the middle.
        let end = t.endDate(at: at(55 * 60))
        XCTAssertEqual(t.activeSeconds(until: end), 40 * 60, accuracy: 0.001)
        // Ending while paused stops the clock at the pause.
        t.pause(at: at(56 * 60))
        XCTAssertEqual(t.endDate(at: at(90 * 60)), at(56 * 60))
        XCTAssertEqual(t.activeSeconds(until: t.endDate(at: at(90 * 60))), 41 * 60, accuracy: 0.001)
    }

    func testTheEndNeverPassesThePlannedEnd() {
        let t = PlayerTimeline(durations: [10, 20], start: t0)
        XCTAssertEqual(t.endDate(at: at(500)), at(30))
        XCTAssertEqual(t.endDate(at: at(-5)), t0)
    }

    func testPausesAreClippedToALeg() {
        var t = PlayerTimeline(durations: [600, 600], start: t0)
        t.pause(at: at(100)); t.resume(at: at(160))
        t.pause(at: at(500)); t.resume(at: at(520))
        XCTAssertEqual(t.pauses(within: at(0), at(300)), [DateInterval(start: at(100), end: at(160))])
        XCTAssertEqual(t.pauses(within: at(120), at(510)), [DateInterval(start: at(120), end: at(160)), DateInterval(start: at(500), end: at(510))])
        XCTAssertTrue(t.pauses(within: at(160), at(500)).isEmpty)
        XCTAssertTrue(t.pauses(within: at(300), at(300)).isEmpty)
    }

    func testHealthGetsAPauseAndAResumeEventForEachPause() {
        let events = PhonePlayer.pauseEvents([DateInterval(start: at(500), end: at(520)), DateInterval(start: at(100), end: at(160))])
        XCTAssertEqual(events.map(\.type), [.pause, .resume, .pause, .resume])
        XCTAssertEqual(events.map(\.dateInterval.start), [at(100), at(160), at(500), at(520)])
        XCTAssertTrue(PhonePlayer.pauseEvents([]).isEmpty)
    }

    func testAZeroLengthStepIsPassedOver() {
        var t = PlayerTimeline(durations: [10, 0, 20], start: t0)
        XCTAssertEqual(t.advance(to: at(10)).map(\.index), [0, 1])
        XCTAssertEqual(t.stepIndex, 2)
        XCTAssertEqual(t.stepStart, at(10))
    }
}
