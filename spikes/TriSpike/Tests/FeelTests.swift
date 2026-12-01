import XCTest
@testable import TriSpike

/// The small controls as plain values: the hours stepper and the scroll place kept across a theme change.
@MainActor
final class FeelTests: XCTestCase {
    func testTheHoursStepStaysInsideThePlanRange() {
        XCTAssertEqual(HoursStepper.stepped(7, by: 1), 8)
        XCTAssertEqual(HoursStepper.stepped(7, by: -1), 6)
        XCTAssertEqual(HoursStepper.stepped(16, by: 1), 16)
        XCTAssertEqual(HoursStepper.stepped(3, by: -1), 3)
        XCTAssertEqual(HoursStepper.stepped(40, by: 0), 16, "a value from outside comes back into range")
        XCTAssertEqual(HoursStepper.range, 3...16)
    }

    func testAScrollPlaceIsHeldForOneRebuildOnly() {
        let memory = ScrollMemory.shared
        memory.clear()
        defer { memory.clear() }
        memory.note("learn", offset: 420)
        XCTAssertNil(memory.take("learn"), "an ordinary first appearance starts at the top")
        memory.holdForRebuild()
        memory.note("learn", offset: 0)
        XCTAssertEqual(memory.take("learn"), 420)
        XCTAssertNil(memory.take("learn"), "handed out once")
        memory.note("learn", offset: -30)
        memory.holdForRebuild()
        XCTAssertEqual(memory.take("learn"), 0, "a bounce above the top is the top")
    }
}
