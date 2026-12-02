import XCTest
@testable import TriSpike

/// WCAG 2.x contrast for every theme, in light and dark. No scripts: the numbers are computed here from the palette values.
/// Text and ink need 4.5:1 (AA). Fills, strokes and the Increase Contrast edge are UI components and need 3:1.
/// No test traps: failures are assertions only.
final class ThemeContrastTests: XCTestCase {
    static func luminance(_ hex: UInt32) -> Double {
        func lin(_ v: UInt32) -> Double {
            let c = Double(v) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin((hex >> 16) & 0xFF) + 0.7152 * lin((hex >> 8) & 0xFF) + 0.0722 * lin(hex & 0xFF)
    }

    static func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private struct Scheme { let name: String; let palette: ThemePalette }
    private func schemes(_ t: Theme) -> [Scheme] { [Scheme(name: "\(t.title) light", palette: t.light), Scheme(name: "\(t.title) dark", palette: t.dark)] }

    private func check(_ fg: UInt32, on bg: UInt32, _ minimum: Double, _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        let r = Self.ratio(fg, bg)
        XCTAssertGreaterThanOrEqual(r, minimum, "\(label): \(String(format: "%.2f", r)):1 is under \(minimum):1", file: file, line: line)
    }

    func testTheRatioFunctionMatchesKnownValues() {
        XCTAssertEqual(Self.ratio(0x000000, 0xFFFFFF), 21, accuracy: 0.01)
        XCTAssertEqual(Self.ratio(0x777777, 0xFFFFFF), 4.48, accuracy: 0.02)
        XCTAssertEqual(Self.ratio(0xFFFFFF, 0xFFFFFF), 1, accuracy: 0.001)
    }

    func testThereAreThreeThemesAndTheFirstIsTheDefault() {
        XCTAssertEqual(Theme.allCases, [.voltage, .tideline, .midnightPlum])
        XCTAssertEqual(Theme.allCases.map(\.title), ["Voltage", "Tideline", "Midnight Plum"])
    }

    func testThemeNamesParseFromLaunchArguments() {
        XCTAssertEqual(Theme.named("voltage"), .voltage)
        XCTAssertEqual(Theme.named("Tideline"), .tideline)
        XCTAssertEqual(Theme.named("midnight plum"), .midnightPlum)
        XCTAssertEqual(Theme.named("MidnightPlum"), .midnightPlum)
        XCTAssertNil(Theme.named("cream"))
    }

    func testTextMeetsAAOnEverySurface() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            for (bgName, bg) in [("background", p.background), ("surface", p.surface), ("elevated", p.surfaceElevated)] {
                check(p.textPrimary, on: bg, 4.5, "\(s.name) textPrimary on \(bgName)")
                check(p.textSecondary, on: bg, 4.5, "\(s.name) textSecondary on \(bgName)")
                check(p.textSecondaryHighContrast, on: bg, 7, "\(s.name) textSecondary (Increase Contrast) on \(bgName)")
                check(p.accent, on: bg, 4.5, "\(s.name) accent on \(bgName)")
            }
            check(p.onAccent, on: p.accent, 4.5, "\(s.name) onAccent on accent")
        } }
    }

    func testSportInksAndStatusColorsMeetAAOnEverySurface() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            let inks: [(String, UInt32)] = [("swimInk", p.swimInk), ("bikeInk", p.bikeInk), ("runInk", p.runInk), ("brickInk", p.brickInk),
                                            ("strengthInk", p.strengthInk), ("success", p.success), ("warning", p.warning), ("destructive", p.destructive)]
            for (bgName, bg) in [("background", p.background), ("surface", p.surface), ("elevated", p.surfaceElevated)] {
                for (name, ink) in inks { check(ink, on: bg, 4.5, "\(s.name) \(name) on \(bgName)") }
            }
        } }
    }

    func testFillsAndEdgesMeetUIContrast() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            let fills: [(String, UInt32)] = [("swimFill", p.swimFill), ("bikeFill", p.bikeFill), ("runFill", p.runFill),
                                             ("brickFill", p.brickFill), ("strengthFill", p.strengthFill),
                                             ("separator (Increase Contrast)", p.separatorHighContrast)]
            for (bgName, bg) in [("background", p.background), ("surface", p.surface), ("elevated", p.surfaceElevated)] {
                for (name, fill) in fills { check(fill, on: bg, 3, "\(s.name) \(name) on \(bgName)") }
            }
        } }
    }

    func testFiveSportHuesAreDistinctInEveryScheme() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            let fills = [p.swimFill, p.bikeFill, p.runFill, p.brickFill, p.strengthFill]
            XCTAssertEqual(Set(fills).count, fills.count, s.name)
            let inks = [p.swimInk, p.bikeInk, p.runInk, p.brickInk, p.strengthInk]
            XCTAssertEqual(Set(inks).count, inks.count, s.name)
        } }
    }

    func testThePlayerIsReadableOnTrueBlackAndOnItsPlate() {
        for t in Theme.allCases {
            let d = t.dark, pl = t.player
            XCTAssertEqual(pl.background, 0x000000)
            for (bgName, bg) in [("black", pl.background), ("plate", pl.plate)] {
                check(pl.textPrimary, on: bg, 4.5, "\(t.title) player textPrimary on \(bgName)")
                check(pl.textSecondary, on: bg, 4.5, "\(t.title) player textSecondary on \(bgName)")
                check(pl.accent, on: bg, 4.5, "\(t.title) player accent on \(bgName)")
                for (name, ink) in [("swimInk", d.swimInk), ("bikeInk", d.bikeInk), ("runInk", d.runInk), ("brickInk", d.brickInk), ("strengthInk", d.strengthInk)] {
                    check(ink, on: bg, 4.5, "\(t.title) player \(name) on \(bgName)")
                }
                for (name, fill) in [("swimFill", d.swimFill), ("bikeFill", d.bikeFill), ("runFill", d.runFill), ("brickFill", d.brickFill), ("strengthFill", d.strengthFill)] {
                    check(fill, on: bg, 3, "\(t.title) player \(name) on \(bgName)")
                }
            }
            check(pl.onAccent, on: pl.accent, 4.5, "\(t.title) player onAccent on accent")
        }
    }

    func testVoltageSignatureColors() {
        // Volt text on the near black primary button in light, black text on the Volt button in dark.
        check(Theme.voltage.light.onAccent, on: Theme.voltage.light.accent, 4.5, "Voltage light button")
        check(Theme.voltage.dark.onAccent, on: Theme.voltage.dark.accent, 4.5, "Voltage dark button")
        // Volt is only ever a fill under black or near black, never text on white.
        XCTAssertLessThan(Self.ratio(0xC8FF00, Theme.voltage.light.background), 3)
        XCTAssertEqual(Theme.voltage.shape.signatureTick, 0xC8FF00)
    }

    func testRadiiFollowTheActiveTheme() {
        let saved = Theme.active
        defer { Theme.active = saved }
        Theme.active = .voltage
        XCTAssertEqual(BL.Radius.card, 12)
        XCTAssertEqual(BL.Radius.chip, 6)
        Theme.active = .midnightPlum
        XCTAssertEqual(BL.Radius.card, 18)
        XCTAssertEqual(BL.Radius.sheet, 32)
        Theme.active = .tideline
        XCTAssertEqual(BL.Radius.button, 12)
    }

    // MARK: The plate, the signal and the sport tints

    func testTextAndSignalMeetAAOnThePlate() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            for (bgName, bg) in [("plate", p.plate), ("plateRaised", p.plateRaised)] {
                check(p.onPlate, on: bg, 4.5, "\(s.name) onPlate on \(bgName)")
                check(p.onPlateSecondary, on: bg, 4.5, "\(s.name) onPlateSecondary on \(bgName)")
                check(p.signal, on: bg, 4.5, "\(s.name) signal on \(bgName)")
            }
            check(p.onSignal, on: p.signal, 4.5, "\(s.name) onSignal on signal")
        } }
    }

    /// On the plate the sport and status colours are the dark palette's, in light and in dark.
    func testSportAndStatusColoursOfTheDarkPaletteAreReadableOnThePlate() {
        for t in Theme.allCases {
            let d = t.dark
            let inks: [(String, UInt32)] = [("swimInk", d.swimInk), ("bikeInk", d.bikeInk), ("runInk", d.runInk), ("brickInk", d.brickInk),
                                            ("strengthInk", d.strengthInk), ("success", d.success), ("warning", d.warning), ("destructive", d.destructive)]
            let fills: [(String, UInt32)] = [("swimFill", d.swimFill), ("bikeFill", d.bikeFill), ("runFill", d.runFill),
                                             ("brickFill", d.brickFill), ("strengthFill", d.strengthFill)]
            for s in schemes(t) {
                for (bgName, bg) in [("plate", s.palette.plate), ("plateRaised", s.palette.plateRaised)] {
                    for (name, ink) in inks { check(ink, on: bg, 4.5, "\(s.name) dark \(name) on \(bgName)") }
                    for (name, fill) in fills { check(fill, on: bg, 3, "\(s.name) dark \(name) on \(bgName)") }
                }
            }
        }
    }

    func testEachSportInkAndPrimaryTextMeetAAOnItsTint() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            let pairs: [(String, UInt32, UInt32)] = [("swim", p.swimInk, p.swimTint), ("bike", p.bikeInk, p.bikeTint), ("run", p.runInk, p.runTint),
                                                     ("brick", p.brickInk, p.brickTint), ("strength", p.strengthInk, p.strengthTint)]
            for (name, ink, tint) in pairs {
                check(ink, on: tint, 4.5, "\(s.name) \(name) ink on its tint")
                check(p.textPrimary, on: tint, 4.5, "\(s.name) textPrimary on \(name) tint")
            }
        } }
    }

    /// Lime needs ink: on Voltage's light canvas and group the signal is far too faint to stand alone.
    func testTheVoltageSignalNeverStandsAloneOnALightSurface() {
        let p = Theme.voltage.light
        XCTAssertEqual(p.signal, 0xC8FF00)
        XCTAssertLessThan(Self.ratio(p.signal, p.background), 3)
        XCTAssertLessThan(Self.ratio(p.signal, p.surface), 3)
        // In light the accent is ink and carries the signal; in dark the accent is the signal.
        XCTAssertEqual(p.onAccent, p.signal)
        XCTAssertEqual(Theme.voltage.dark.accent, Theme.voltage.dark.signal)
    }

    /// Hue of a colour in degrees, 0 to 360.
    static func hue(_ hex: UInt32) -> Double {
        let r = Double((hex >> 16) & 0xFF) / 255, g = Double((hex >> 8) & 0xFF) / 255, b = Double(hex & 0xFF) / 255
        let hi = max(r, g, b), lo = min(r, g, b), delta = hi - lo
        guard delta > 0 else { return 0 }
        var h: Double
        if hi == r { h = (g - b) / delta } else if hi == g { h = 2 + (b - r) / delta } else { h = 4 + (r - g) / delta }
        h *= 60
        return h < 0 ? h + 360 : h
    }

    func testTheHueFunctionMatchesKnownValues() {
        XCTAssertEqual(Self.hue(0xFF0000), 0, accuracy: 0.01)
        XCTAssertEqual(Self.hue(0x00FF00), 120, accuracy: 0.01)
        XCTAssertEqual(Self.hue(0x0000FF), 240, accuracy: 0.01)
        XCTAssertEqual(Self.hue(0xFF00FF), 300, accuracy: 0.01)
    }

    /// Swim is blue, bike is orange to amber, run is pink, in every theme and both appearances.
    func testEachSportKeepsItsHueFamilyInEveryTheme() {
        for t in Theme.allCases { for s in schemes(t) {
            let p = s.palette
            let families: [(String, UInt32, ClosedRange<Double>)] = [
                ("swimInk", p.swimInk, 190...220), ("swimFill", p.swimFill, 190...220),
                ("bikeInk", p.bikeInk, 15...50), ("bikeFill", p.bikeFill, 15...50),
                ("runInk", p.runInk, 325...355), ("runFill", p.runFill, 325...355),
            ]
            for (name, color, range) in families {
                let h = Self.hue(color)
                XCTAssertTrue(range.contains(h), "\(s.name) \(name): hue \(String(format: "%.0f", h)) is outside \(range)")
            }
        } }
    }

    func testGroupsAreTheSameRadiusInEveryThemeAndThePlateFollowsTheTheme() {
        let saved = Theme.active
        defer { Theme.active = saved }
        for (theme, hero) in [(Theme.voltage, 24.0), (.tideline, 28.0), (.midnightPlum, 30.0)] {
            Theme.active = theme
            XCTAssertEqual(BL.Radius.group, 16)
            XCTAssertEqual(BL.Radius.hero, hero)
        }
    }
}
