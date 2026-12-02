import XCTest
@testable import TriSpike

/// The two promises setup makes: a pace is the athlete's own only when they chose it, and the safety note is
/// confirmed only after it has been on screen.
@MainActor
final class EffortNumbersAndSafetyTests: XCTestCase {
    private func swimRow(_ value: Double? = nil) -> PaceEntry {
        PaceEntry(value: value, range: 50...240, start: 105)
    }

    func testOpeningAndClosingAPaceRowKeepsNothing() {
        var row = swimRow()
        row.toggle()
        XCTAssertTrue(row.isOpen)
        XCTAssertNil(row.value, "Opening the wheels must not save the pace they open on")
        XCTAssertEqual(row.wheelSeconds, 105, "The wheels still open on a likely pace")
        row.toggle()
        XCTAssertFalse(row.isOpen)
        XCTAssertNil(row.value, "Closing the wheels untouched leaves the estimate in place")
    }

    func testAPaceIsKeptOnlyWhenAWheelTurnsOrItIsUsed() {
        var turned = swimRow()
        turned.toggle()
        turned.turned(to: 98)
        XCTAssertEqual(turned.value, 98)

        var used = swimRow()
        used.toggle()
        used.useShown()
        XCTAssertEqual(used.value, 105)
        XCTAssertFalse(used.isOpen)

        used.useEstimate()
        XCTAssertNil(used.value)
    }

    func testWheelsCannotLeaveAPaceOutsideTheRange() {
        var row = swimRow()
        row.turned(to: 10)
        XCTAssertEqual(row.value, 50)
        row.turned(to: 299)
        XCTAssertEqual(row.value, 240)
    }

    /// An untouched pace stays an estimate for the plan engine, even with estimates switched off.
    func testAnUntouchedPaceStaysAnEstimateForThePlan() {
        var data = SetupData()
        data.useEstimates = false
        var row = swimRow(data.cssSecondsPer100)
        row.toggle()
        row.toggle()
        data.cssSecondsPer100 = row.value
        let marks = EngineBuilder.benchmarks(data, today: Date())
        XCTAssertEqual(marks.cssSecondsPer100m?.isEstimated, true)
    }

    func testSafetyNoteMustBeShownBeforeItCanBeConfirmed() {
        let last = OnboardingFlow.stepCount - 1
        XCTAssertEqual(OnboardingFlow.primaryTitle(step: last, editing: false, safetyShown: false), "Read the safety note")
        XCTAssertFalse(OnboardingFlow.canAcknowledge(step: last, editing: false, safetyShown: false))
        XCTAssertEqual(OnboardingFlow.primaryTitle(step: last, editing: false, safetyShown: true), "I understand, start training")
        XCTAssertTrue(OnboardingFlow.canAcknowledge(step: last, editing: false, safetyShown: true))
        // Changing answers later never takes the acknowledgement again.
        XCTAssertEqual(OnboardingFlow.primaryTitle(step: last, editing: true, safetyShown: false), "Save changes")
        XCTAssertFalse(OnboardingFlow.canAcknowledge(step: last, editing: true, safetyShown: true))
        XCTAssertFalse(OnboardingFlow.canAcknowledge(step: 2, editing: false, safetyShown: true))
    }

    func testClockTimesAreWrittenOneWayAndHeldTogether() {
        let text = EngineBuilder.clockStyle("Wake up at 4:00 AM. That is a 7:05 AM start.")
        XCTAssertEqual(text, "Wake up at 4:00\u{00A0}am. That is a 7:05\u{00A0}am start.")
        XCTAssertEqual("1 h 59 min".unbroken, "1\u{00A0}h\u{00A0}59\u{00A0}min")
    }
}
