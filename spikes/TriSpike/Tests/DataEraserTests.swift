import XCTest
@testable import TriSpike

/// Delete everything really removes what the app keeps, and the policy copy stays inside the spec's wording rules.
@MainActor
final class DataEraserTests: XCTestCase {
    func testEraseAllRemovesStoredKeys() {
        let d = UserDefaults.standard
        let keys = ["trispike.easedweeks.v1", "brickline.completions.v1", "brickline.readiness.v1",
                    "brickline.demo.planStart", "blThemeChoice", "trispike.strava.shared.v1", "trispike.skipped.v1",
                    "trispike.healthmatch.ignored.v1"]
        for k in keys { d.set("x", forKey: k) }
        DataEraser.eraseAll()
        for k in keys { XCTAssertNil(d.object(forKey: k), "\(k) should be gone") }
    }

    func testEraseAllResetsWhatIsHeldInMemoryToo() {
        let savedTheme = ThemeStore.shared.theme
        defer { ThemeStore.shared.theme = savedTheme; DataEraser.eraseAll() }
        ThemeStore.shared.theme = .midnightPlum
        var d = SetupData()
        d.hasOnboarded = true
        d.raceDate = EngineBuilder.calendar().addDays(83, to: Demo.today)
        UserSetup.shared.data = d
        let adapter = EngineAdapter.shared
        if let s = adapter.model.week.flatMap(\.sessions).first {
            adapter.skip(s)
            XCTAssertFalse(adapter.skipped.isEmpty)
        }
        DataEraser.eraseAll()
        XCTAssertEqual(ThemeStore.shared.theme, .voltage, "the theme goes back to the first one at once")
        XCTAssertEqual(Theme.active, .voltage)
        XCTAssertNil(UserDefaults.standard.object(forKey: Theme.storageKey))
        XCTAssertTrue(adapter.skipped.isEmpty)
        XCTAssertTrue(adapter.completions.isEmpty)
        XCTAssertFalse(UserSetup.shared.data.hasOnboarded)
        // Strava is off in this build (no proxy address), and stays off rather than showing a connection.
        XCTAssertFalse(StravaClient.shared.isConnected)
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
