import XCTest
@testable import TriSpike

/// Delete everything really removes what the app keeps, and the policy copy stays inside the spec's wording rules.
@MainActor
final class DataEraserTests: XCTestCase {
    func testEraseAllRemovesStoredKeys() {
        let d = UserDefaults.standard
        let keys = ["trispike.easedweeks.v1", "brickline.completions.v1", "brickline.readiness.v1",
                    "brickline.demo.planStart", "blThemeChoice", "trispike.strava.shared.v1"]
        for k in keys { d.set("x", forKey: k) }
        DataEraser.eraseAll()
        for k in keys { XCTAssertNil(d.object(forKey: k), "\(k) should be gone") }
    }

    func testPrivacyLinkIsOffWhenNotConfigured() {
        XCTAssertNil(PrivacyLinks.url("KeyThatDoesNotExist", bundle: Bundle(for: DataEraserTests.self)))
    }

    func testPolicyCopyAvoidsBannedWordsAndDashes() {
        let banned = ["diagnos", "treat", "doctor", "injur", "illness", "prevent", "medical grade", "clinical", "ai coach"]
        let text = PrivacyPolicyView.sections.map { $0.0 + " " + $0.1 }.joined(separator: " ").lowercased()
        for w in banned { XCTAssertFalse(text.contains(w), "policy copy contains \(w)") }
        XCTAssertFalse(text.contains("\u{2013}") || text.contains("\u{2014}"))
    }
}
