import SwiftUI
import UIKit

// MARK: Themes

/// Every color of one look in one appearance (light or dark), as 0xRRGGBB. Plain numbers keep the contrast tests free of UI types.
/// Ink colors text, symbols and targets. Fill colors Profile blocks and strokes only, never text.
struct ThemePalette: Equatable {
    var background, surface, surfaceElevated: UInt32
    var separator, separatorHighContrast: UInt32
    var textPrimary, textSecondary, textSecondaryHighContrast: UInt32
    var accent, onAccent: UInt32
    var swimInk, swimFill, bikeInk, bikeFill, runInk, runFill: UInt32
    /// Reserved hues for a brick shown as one block and for strength work. No screen draws them yet (a brick shows
    /// each leg in its own sport color), but they are held to the same contrast rules so they are ready to use.
    var brickInk, brickFill, strengthInk, strengthFill: UInt32
    var success, warning, destructive: UInt32
    /// The plate: the one dark surface a screen may carry, a disc or track raised on it, and the text on it.
    var plate, plateRaised, onPlate, onPlateSecondary: UInt32
    /// The live mark (lime in Voltage) and the ink that sits on it. On a light surface the signal always needs ink under it.
    var signal, onSignal: UInt32
    /// Solid discs behind a sport glyph. Each sport ink clears 4.5:1 on its own tint.
    var swimTint, bikeTint, runTint, brickTint, strengthTint: UInt32
}

/// The player is always true black. It reads the dark palette, plus these four.
struct ThemePlayerPalette: Equatable {
    var background: UInt32 = 0x000000
    var textPrimary, textSecondary, accent, onAccent, plate: UInt32
}

/// Radii and the few shape habits that make a theme feel different.
struct ThemeShape: Equatable {
    var card, chip, button, sheet, block, plate: CGFloat
    /// Primary buttons are a full height pill.
    var pillPrimary: Bool
    /// Sport chips are capsules instead of rounded rectangles.
    var capsuleChip: Bool
    /// The signature colour of a theme (Voltage lime). Data only: nothing draws a stripe with it.
    var signatureTick: UInt32?
    /// Kept as data. Nothing draws from it since the redesign.
    var editorialDetails: Bool
}

/// Type habits that change per theme. Everything is a system font.
struct ThemeType: Equatable {
    enum Display { case expandedHeavy, expandedBold, serif }
    var display: Display
    var labelUppercase: Bool
    var labelTracking: CGFloat
    var labelSmallCaps: Bool
}

/// The three looks. Each draws every screen from the same token names (`BL.*`).
enum Theme: String, CaseIterable, Identifiable {
    case voltage, tideline, midnightPlum

    var id: String { rawValue }

    /// Plain name shown in Appearance and accepted after `-theme`.
    var title: String {
        switch self {
        case .voltage: return "Voltage"
        case .tideline: return "Tideline"
        case .midnightPlum: return "Midnight Plum"
        }
    }

    static let storageKey = "blThemeChoice"

    /// Case and spacing insensitive: "midnight plum", "MidnightPlum" and "midnightplum" all match.
    static func named(_ text: String) -> Theme? {
        let wanted = LaunchArgs.normalized(text)
        return allCases.first { LaunchArgs.normalized($0.rawValue) == wanted || LaunchArgs.normalized($0.title) == wanted }
    }

    /// The theme of this process. The launch argument `-theme <name>` wins, then the saved choice, then the first theme.
    static var active: Theme = launchChoice() ?? saved() ?? .voltage

    private static func launchChoice() -> Theme? {
        guard LaunchArgs.enabled else { return nil }
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(where: { $0.lowercased() == "-theme" }), i + 1 < args.count else { return nil }
        // A name may be written as two words ("Midnight Plum" in quotes arrives as one argument, unquoted as two).
        var words = [args[i + 1]]
        if i + 2 < args.count, !args[i + 2].hasPrefix("-") { words.append(args[i + 2]) }
        return named(words.joined(separator: " ")) ?? named(words[0])
    }

    private static func saved() -> Theme? {
        UserDefaults.standard.string(forKey: storageKey).flatMap(named)
    }

    // MARK: Data

    var light: ThemePalette {
        switch self {
        case .voltage:
            return ThemePalette(
                background: 0xF2F4F8, surface: 0xFFFFFF, surfaceElevated: 0xFFFFFF,
                separator: 0xD5DAE3, separatorHighContrast: 0x6B7385,
                textPrimary: 0x0B0C10, textSecondary: 0x4A5160, textSecondaryHighContrast: 0x0B0C10,
                accent: 0x0B0C10, onAccent: 0xC8FF00,
                swimInk: 0x0A5C9E, swimFill: 0x1E8FE8, bikeInk: 0xA83F00, bikeFill: 0xC84A00, runInk: 0xC2185B, runFill: 0xE0306F,
                brickInk: 0x5B3FBF, brickFill: 0x7A5AE0, strengthInk: 0x0B6B66, strengthFill: 0x12877F,
                success: 0x0F6B3A, warning: 0x9A4A00, destructive: 0xC0262D,
                plate: 0x0B0C10, plateRaised: 0x20232B, onPlate: 0xF4F6FA, onPlateSecondary: 0xA0A8B8, signal: 0xC8FF00, onSignal: 0x0B0C10,
                swimTint: 0xDFEFFC, bikeTint: 0xF7E6DB, runTint: 0xFBE2EB, brickTint: 0xECE8FB, strengthTint: 0xDEEEED)
        case .tideline:
            return ThemePalette(
                background: 0xE8EDF1, surface: 0xF8FAFB, surfaceElevated: 0xFFFFFF,
                separator: 0xC9D3DB, separatorHighContrast: 0x5B6B78,
                textPrimary: 0x0E1A22, textSecondary: 0x435360, textSecondaryHighContrast: 0x0E1A22,
                accent: 0x0A5568, onAccent: 0xFFFFFF,
                swimInk: 0x0A5FA5, swimFill: 0x1F7FD0, bikeInk: 0x8A4F00, bikeFill: 0xB36A00, runInk: 0xA3265B, runFill: 0xBF3070,
                brickInk: 0x5A3EA6, brickFill: 0x7557C7, strengthInk: 0x4F5B1A, strengthFill: 0x6B7A22,
                success: 0x1B6B3F, warning: 0x914A00, destructive: 0xB3261E,
                plate: 0x0B2630, plateRaised: 0x173A47, onPlate: 0xEAF0F4, onPlateSecondary: 0xA3B4BF, signal: 0x7FD3E0, onSignal: 0x0D1317,
                swimTint: 0xDAE9F5, bikeTint: 0xEEE6D8, runTint: 0xF0DEE8, brickTint: 0xE6E3F4, strengthTint: 0xE4E8DD)
        case .midnightPlum:
            return ThemePalette(
                background: 0xF1EEF6, surface: 0xFBFAFD, surfaceElevated: 0xFFFFFF,
                separator: 0xCFC8DB, separatorHighContrast: 0x6F6580,
                textPrimary: 0x1A1423, textSecondary: 0x5A5068, textSecondaryHighContrast: 0x1A1423,
                accent: 0x4A2A82, onAccent: 0xF6F1FF,
                swimInk: 0x0D5F96, swimFill: 0x1F7DC0, bikeInk: 0x7A5200, bikeFill: 0xB07800, runInk: 0xA02A55, runFill: 0xC23A6C,
                brickInk: 0x0A6A3A, brickFill: 0x12875F, strengthInk: 0x4A5560, strengthFill: 0x667380,
                success: 0x1E6B45, warning: 0x94430F, destructive: 0xB3261E,
                plate: 0x24173A, plateRaised: 0x36254F, onPlate: 0xF1ECF6, onPlateSecondary: 0xB9AEC8, signal: 0xCDA8F5, onSignal: 0x140F1A,
                swimTint: 0xDCE8F4, bikeTint: 0xF0E8DA, runTint: 0xF3DFE9, brickTint: 0xDAEAE7, strengthTint: 0xE6E7EC)
        }
    }

    var dark: ThemePalette {
        switch self {
        case .voltage:
            return ThemePalette(
                background: 0x0B0C10, surface: 0x15171D, surfaceElevated: 0x20232B,
                separator: 0x2A2E38, separatorHighContrast: 0x8A93A6,
                textPrimary: 0xF4F6FA, textSecondary: 0xA0A8B8, textSecondaryHighContrast: 0xF4F6FA,
                accent: 0xC8FF00, onAccent: 0x0B0C10,
                swimInk: 0x5CC8FF, swimFill: 0x2DB4FF, bikeInk: 0xFF9A3D, bikeFill: 0xFF8A1F, runInk: 0xFF6BA3, runFill: 0xFF3D86,
                brickInk: 0xB79CFF, brickFill: 0x9B7BFF, strengthInk: 0x4FE0D2, strengthFill: 0x1FC7B8,
                success: 0x4FE08A, warning: 0xFFB02E, destructive: 0xFF6B63,
                plate: 0x20232B, plateRaised: 0x2E323D, onPlate: 0xF4F6FA, onPlateSecondary: 0xB0B7C6, signal: 0xC8FF00, onSignal: 0x0B0C10,
                swimTint: 0x1B3D53, bikeTint: 0x4D331D, runTint: 0x4D2036, brickTint: 0x352F53, strengthTint: 0x174142)
        case .tideline:
            return ThemePalette(
                background: 0x0D1317, surface: 0x151C22, surfaceElevated: 0x1E272F,
                separator: 0x2B363F, separatorHighContrast: 0x8796A3,
                textPrimary: 0xEAF0F4, textSecondary: 0x9DAAB6, textSecondaryHighContrast: 0xEAF0F4,
                accent: 0x7FD3E0, onAccent: 0x0D1317,
                swimInk: 0x6BC1FF, swimFill: 0x3AA3F0, bikeInk: 0xFFC25A, bikeFill: 0xF2A93B, runInk: 0xFF8FA8, runFill: 0xF0688A,
                brickInk: 0xBBA6F5, brickFill: 0x9A82E8, strengthInk: 0xC9D66B, strengthFill: 0xA9B845,
                success: 0x5FD68D, warning: 0xF5A94A, destructive: 0xFF7A70,
                plate: 0x1E272F, plateRaised: 0x2A3640, onPlate: 0xEAF0F4, onPlateSecondary: 0xA9B5C0, signal: 0x7FD3E0, onSignal: 0x0D1317,
                swimTint: 0x1E3C53, bikeTint: 0x4A3E28, runTint: 0x4A2E3B, brickTint: 0x353452, strengthTint: 0x39412A)
        case .midnightPlum:
            return ThemePalette(
                background: 0x140F1A, surface: 0x1D1625, surfaceElevated: 0x281F32,
                separator: 0x3A2F47, separatorHighContrast: 0x9A8EAD,
                textPrimary: 0xF1ECF6, textSecondary: 0xB1A6BE, textSecondaryHighContrast: 0xF1ECF6,
                accent: 0xCDA8F5, onAccent: 0x140F1A,
                swimInk: 0x86C8F5, swimFill: 0x3C9BE0, bikeInk: 0xF4C45A, bikeFill: 0xE3A62C, runInk: 0xFF9DB8, runFill: 0xEE6E93,
                brickInk: 0x5FD3A8, brickFill: 0x2FB88A, strengthInk: 0xB8C4CF, strengthFill: 0x8C9AA8,
                success: 0x6FD09A, warning: 0xF2A650, destructive: 0xF47B72,
                plate: 0x281F32, plateRaised: 0x362B43, onPlate: 0xF1ECF6, onPlateSecondary: 0xBBB0C8, signal: 0xCDA8F5, onSignal: 0x140F1A,
                swimTint: 0x243652, bikeTint: 0x4D3927, runTint: 0x4F2B3F, brickTint: 0x213D3D, strengthTint: 0x383644)
        }
    }

    var player: ThemePlayerPalette {
        let d = dark
        return ThemePlayerPalette(textPrimary: d.textPrimary, textSecondary: d.textSecondary, accent: d.accent, onAccent: d.onAccent, plate: d.surfaceElevated)
    }

    var shape: ThemeShape {
        switch self {
        case .voltage:
            return ThemeShape(card: 12, chip: 6, button: 10, sheet: 24, block: 2, plate: 18,
                              pillPrimary: true, capsuleChip: false, signatureTick: 0xC8FF00, editorialDetails: false)
        case .tideline:
            return ThemeShape(card: 16, chip: 10, button: 12, sheet: 28, block: 3, plate: 22,
                              pillPrimary: false, capsuleChip: false, signatureTick: nil, editorialDetails: false)
        case .midnightPlum:
            return ThemeShape(card: 18, chip: 12, button: 12, sheet: 32, block: 3, plate: 24,
                              pillPrimary: true, capsuleChip: true, signatureTick: nil, editorialDetails: true)
        }
    }

    var type: ThemeType {
        switch self {
        case .voltage: return ThemeType(display: .expandedHeavy, labelUppercase: true, labelTracking: 0.6, labelSmallCaps: false)
        case .tideline: return ThemeType(display: .expandedBold, labelUppercase: false, labelTracking: 0.3, labelSmallCaps: true)
        case .midnightPlum: return ThemeType(display: .serif, labelUppercase: false, labelTracking: 0.6, labelSmallCaps: true)
        }
    }
}

/// Saved choice and live updates. Changing the theme redraws the whole shell (ContentView keys its content on `theme`).
@MainActor
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()
    @Published var theme: Theme = Theme.active {
        didSet {
            guard theme != oldValue else { return }
            Theme.active = theme
            UserDefaults.standard.set(theme.rawValue, forKey: Theme.storageKey)
            // The rebuilt shell creates new navigation bars, which pick up the new title voice.
            BLNavigation.apply()
        }
    }
    private init() {}
}

// MARK: Tokens

/// Design tokens. The system is written down in `DESIGN.md` beside the project file: three surface levels
/// (canvas, group, plate) separated by value, one tint for controls, and a signal that means live. Every value
/// resolves from the active theme, and screens use these names only: no raw hex, no opacity tints.
enum BL {
    // Surfaces: canvas, group, sheet.
    static var background: Color { color(\.background) }
    static var surface: Color { color(\.surface) }
    static var surfaceElevated: Color { color(\.surfaceElevated) }
    static var separator: Color { color(\.separator, highContrast: \.separatorHighContrast) }
    /// The Increase Contrast edge on its own, for a 1 pt outline that only exists in that setting.
    static var separatorHighContrast: Color { color(\.separatorHighContrast) }
    /// Quiet control fill for secondary buttons and tracks: the separator value in every contrast setting.
    static var controlFill: Color { color(\.separator) }

    // The plate: one dark surface per screen at most. `plateRaised` is a disc or track sitting on it.
    static var plate: Color { color(\.plate) }
    static var plateRaised: Color { color(\.plateRaised) }
    static var onPlate: Color { color(\.onPlate) }
    static var onPlateSecondary: Color { color(\.onPlateSecondary) }
    /// The live mark. Only on the plate, on ink, or (dark appearance) as the accent itself. Never on a light surface.
    static var signal: Color { color(\.signal) }
    static var onSignal: Color { color(\.onSignal) }

    // Text and accent
    static var textPrimary: Color { color(\.textPrimary) }
    static var textSecondary: Color { color(\.textSecondary, highContrast: \.textSecondaryHighContrast) }
    static var accent: Color { color(\.accent) }
    static var onAccent: Color { color(\.onAccent) }

    // Sport
    static var swimInk: Color { color(\.swimInk) }
    static var swimFill: Color { color(\.swimFill) }
    static var bikeInk: Color { color(\.bikeInk) }
    static var bikeFill: Color { color(\.bikeFill) }
    static var runInk: Color { color(\.runInk) }
    static var runFill: Color { color(\.runFill) }
    /// Solid disc behind a sport glyph.
    static var swimTint: Color { color(\.swimTint) }
    static var bikeTint: Color { color(\.bikeTint) }
    static var runTint: Color { color(\.runTint) }

    // Status (warning is text only, and only for real warnings)
    static var success: Color { color(\.success) }
    static var warning: Color { color(\.warning) }
    static var destructive: Color { color(\.destructive) }

    /// The signature colour of a theme, when it has one. Kept as data; nothing draws a stripe with it.
    static var signature: Color? { Theme.active.shape.signatureTick.map { Color(uiColor: UIColor(hex: $0)) } }

    // The player is always true black and always uses the dark tokens.
    static var playerBackground: Color { Color.black }
    enum Player {
        private static var p: ThemePlayerPalette { Theme.active.player }
        private static var d: ThemePalette { Theme.active.dark }
        private static func c(_ hex: UInt32) -> Color { Color(uiColor: UIColor(hex: hex)) }
        static var textPrimary: Color { c(p.textPrimary) }
        static var textSecondary: Color { c(p.textSecondary) }
        static var accent: Color { c(p.accent) }
        static var onAccent: Color { c(p.onAccent) }
        static var plate: Color { c(p.plate) }
        static var swimFill: Color { c(d.swimFill) }
        static var bikeFill: Color { c(d.bikeFill) }
        static var runFill: Color { c(d.runFill) }
        static var swimInk: Color { c(d.swimInk) }
        static var bikeInk: Color { c(d.bikeInk) }
        static var runInk: Color { c(d.runInk) }
    }

    // Spacing. Screens use these names only.
    enum Space {
        static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 24, xxl: CGFloat = 32, xxxl: CGFloat = 48
        static let gutter: CGFloat = 20
        static let cardPadding: CGFloat = 16
        /// Inside a group, or between related items.
        static let cardGap: CGFloat = 12
        /// Between sections: more above a heading than below it.
        static let sectionGap: CGFloat = 32
        /// Between a heading and its content.
        static let headingGap: CGFloat = 8
        /// Row padding inside a group.
        static let rowV: CGFloat = 12, rowH: CGFloat = 16
        static let platePadding: CGFloat = 20
        /// Widest a reading column gets.
        static let readingWidth: CGFloat = 560
    }

    // Radii. Group and control shapes are the same in every theme; the plate and the chart blocks follow the theme.
    enum Radius {
        static var card: CGFloat { Theme.active.shape.card }
        /// Inset groups: 16 pt continuous in every theme.
        static let group: CGFloat = 16
        /// The plate.
        static var hero: CGFloat { Theme.active.shape.plate + 6 }
        @available(*, deprecated, message: "Use Radius.group")
        static var largeCard: CGFloat { group }
        static var chip: CGFloat { Theme.active.shape.chip }
        static var button: CGFloat { Theme.active.shape.button }
        @available(*, deprecated, message: "Buttons are Capsule()")
        static var primaryButton: CGFloat { 26 }
        static var sheet: CGFloat { Theme.active.shape.sheet }
        static var block: CGFloat { Theme.active.shape.block }
        static var plate: CGFloat { Theme.active.shape.plate }
    }

    @available(*, deprecated, message: "Use SportDisc")
    static var chipShape: AnyShape { AnyShape(Capsule()) }

    /// Edge width under Increase Contrast.
    static func edgeWidth(_ contrast: ColorSchemeContrast) -> CGFloat {
        contrast == .increased ? 1 : 0.5
    }

    /// The same token as a UIKit colour, for the navigation bar appearance.
    static func uiColor(_ kp: KeyPath<ThemePalette, UInt32>, highContrast: KeyPath<ThemePalette, UInt32>? = nil) -> UIColor {
        let light = Theme.active.light, dark = Theme.active.dark
        return UIColor { traits in
            let p = traits.userInterfaceStyle == .dark ? dark : light
            if traits.accessibilityContrast == .high, let hc = highContrast { return UIColor(hex: p[keyPath: hc]) }
            return UIColor(hex: p[keyPath: kp])
        }
    }

    private static func color(_ kp: KeyPath<ThemePalette, UInt32>, highContrast: KeyPath<ThemePalette, UInt32>? = nil) -> Color {
        Color(uiColor: uiColor(kp, highContrast: highContrast))
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    /// A fixed color from 0xRRGGBB, the same in light and dark.
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}

extension EnvironmentValues {
    /// True inside a `Plate`. Components read it to switch to the plate's own text, signal and raised colours.
    @Entry var onPlate: Bool = false
}

// MARK: Type

/// Typography roles (DESIGN.md, Typography). System faces only, every size a Dynamic Type style. Screens call these
/// roles and never a raw `.font(.subheadline)`. Four weights, one job each: regular reads, semibold labels controls
/// and rows, bold titles, heavy counts.
enum BLFont {
    private static var voice: ThemeType.Display { Theme.active.type.display }

    /// Tracking that goes with `display`: large counts want their letters a little closer.
    static let displayTracking: CGFloat = -1

    /// One short count per screen at most, in the theme's display voice. Pass a size from
    /// `@ScaledMetric(relativeTo: .largeTitle)` (96 for the race countdown, 56 for a done time) and add
    /// `.tracking(BLFont.displayTracking)` on the text.
    static func display(_ size: CGFloat) -> Font { display(size, for: Theme.active) }

    /// The display voice of a named theme, for the appearance tiles.
    static func display(_ size: CGFloat, for theme: Theme) -> Font {
        switch theme.type.display {
        case .expandedHeavy: return Font.system(size: size, weight: .heavy).width(.expanded).monospacedDigit()
        case .expandedBold: return Font.system(size: size, weight: .bold).width(.expanded).monospacedDigit()
        case .serif: return Font.system(size: size, weight: .semibold, design: .serif).monospacedDigit()
        }
    }

    /// The player clock and the race morning time remaining: compressed heavy, the same in every theme.
    /// The size comes from the width through `clockSize(width:hours:)` and stays fixed for the session.
    static func clock(_ size: CGFloat) -> Font {
        Font.system(size: size, weight: .heavy).width(.compressed).monospacedDigit()
    }

    /// Clock size for a width: mm:ss fills the width at width / 2.3, h:mm:ss at width / 3.1, never over 220.
    static func clockSize(width: CGFloat, hours: Bool) -> CGFloat {
        min(220, width / (hours ? 3.1 : 2.3))
    }

    /// Top-level titles and onboarding page titles. The navigation bar gets the same voice from `BLNavigation`.
    static var screenTitle: Font {
        switch voice {
        case .expandedHeavy, .expandedBold: return Font.largeTitle.weight(.bold).width(.expanded)
        case .serif: return Font.system(.largeTitle, design: .serif, weight: .bold)
        }
    }
    /// Session name, plan hero, sheet titles.
    static var title: Font {
        voice == .serif ? Font.system(.title, design: .serif, weight: .semibold) : Font.title.weight(.bold)
    }
    /// Section heads, sentence case.
    static var heading: Font { Font.title3.weight(.semibold) }
    /// Row titles.
    static var headline: Font { Font.headline }
    /// All reading text, in primary ink.
    static var body: Font { Font.body }
    /// Button labels and emphasised row values.
    static var bodyEmphasis: Font { Font.body.weight(.semibold) }
    /// Metadata only.
    static var secondary: Font { Font.subheadline }
    /// Footers, caveats, small notes.
    static var caption: Font { Font.footnote }
    /// Readout labels and axis labels: sentence case, no tracking.
    static var label: Font { Font.footnote.weight(.medium) }
    /// Units keep their case: m is meters, M is not.
    static var unit: Font { Font.footnote.weight(.semibold) }
    /// The headline readout on a plate.
    static var numeralL: Font {
        switch voice {
        case .expandedHeavy: return Font.largeTitle.weight(.heavy).width(.expanded).monospacedDigit()
        case .expandedBold: return Font.largeTitle.weight(.bold).width(.expanded).monospacedDigit()
        case .serif: return Font.system(.largeTitle, design: .serif, weight: .semibold).monospacedDigit()
        }
    }
    /// Secondary readouts, days to race, totals.
    static var numeralM: Font {
        switch voice {
        case .expandedHeavy, .expandedBold: return Font.title3.weight(.semibold).width(.expanded).monospacedDigit()
        case .serif: return Font.system(.title3, design: .serif, weight: .semibold).monospacedDigit()
        }
    }
    /// Tables: step durations, dates, leg times.
    static var rowNumeral: Font { Font.body.weight(.semibold).monospacedDigit() }
    /// Weekday abbreviations, the one place uppercase lives. Use `.blWeekday()` to get the case and tracking too.
    static var weekday: Font { Font.caption2.weight(.semibold) }
    static let weekdayTracking: CGFloat = 0.4
    /// Lab screen only.
    static var labMono: Font { Font.footnote.monospaced() }

    // Names from before the redesign. Each renders the new role until its screen moves over.
    @available(*, deprecated, renamed: "title") static var sessionName: Font { title }
    @available(*, deprecated, renamed: "body") static var purpose: Font { body }
    @available(*, deprecated, renamed: "numeralL") static var largeValue: Font { numeralL }
    @available(*, deprecated, renamed: "numeralM") static var readoutValue: Font { numeralM }
    @available(*, deprecated, renamed: "secondary") static var meta: Font { secondary }
    @available(*, deprecated, renamed: "numeralM") static var arcCountdown: Font { numeralM }
    @available(*, deprecated, renamed: "display(_:)") static func hero(_ size: CGFloat) -> Font { display(size) }
    @available(*, deprecated, message: "Labels are sentence case") static var labelUppercase: Bool { false }
    @available(*, deprecated, message: "Labels carry no tracking") static var labelTracking: CGFloat { 0 }
}

/// Label look from before the redesign. Now the plain label role: sentence case, no tracking.
struct BLLabelStyle: ViewModifier {
    func body(content: Content) -> some View { content.font(BLFont.label) }
}

/// Weekday abbreviations: the weekday role with its uppercase and tracking.
struct BLWeekdayStyle: ViewModifier {
    func body(content: Content) -> some View {
        content.font(BLFont.weekday).textCase(.uppercase).tracking(BLFont.weekdayTracking)
    }
}

// MARK: Navigation bar

/// The navigation bar in the theme's voice. The large title takes `screenTitle` (expanded bold, New York in Midnight
/// Plum) in primary ink; the inline title stays the system's. The bar is clear at the top of a scroll view and takes
/// the system material once content scrolls under it. Nobody draws a title by hand.
@MainActor
enum BLNavigation {
    static func apply() {
        let ink = BL.uiColor(\.textPrimary)
        let largeFont: UIFont
        switch Theme.active.type.display {
        case .expandedHeavy, .expandedBold:
            largeFont = UIFontMetrics(forTextStyle: .largeTitle)
                .scaledFont(for: UIFont.systemFont(ofSize: 34, weight: .bold, width: .expanded))
        case .serif:
            let base = UIFont.preferredFont(forTextStyle: .largeTitle).fontDescriptor
            let serif = base.withDesign(.serif)?.withSymbolicTraits(.traitBold) ?? base
            largeFont = UIFont(descriptor: serif, size: 0)
        }

        let edge = UINavigationBarAppearance()
        edge.configureWithTransparentBackground()
        edge.largeTitleTextAttributes = [.font: largeFont, .foregroundColor: ink]
        edge.titleTextAttributes = [.foregroundColor: ink]

        let standard = UINavigationBarAppearance()
        standard.configureWithDefaultBackground()
        standard.largeTitleTextAttributes = [.font: largeFont, .foregroundColor: ink]
        standard.titleTextAttributes = [.foregroundColor: ink]

        let bar = UINavigationBar.appearance()
        bar.standardAppearance = standard
        bar.compactAppearance = standard
        bar.scrollEdgeAppearance = edge
        bar.compactScrollEdgeAppearance = edge
    }
}

// MARK: Surfaces

/// Group surface: solid, 16 pt continuous corners, separated from the canvas by value alone. No hairline in light
/// or dark; under Increase Contrast every group gets a 1 pt `separatorHighContrast` edge.
/// `radius` and `padded` let components that pad themselves share the same rule.
struct CardBackground: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    var radius: CGFloat = BL.Radius.group
    var padded: Bool = true
    func body(content: Content) -> some View {
        content
            .padding(padded ? BL.Space.cardPadding : 0)
            .background(BL.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(BL.separatorHighContrast, lineWidth: 1)
                }
            }
    }
}

extension View {
    /// Group surface: objects get one, prose does not. Never inside another group or a plate.
    func group(padded: Bool = true) -> some View { modifier(CardBackground(padded: padded)) }

    @available(*, deprecated, renamed: "group()")
    func card() -> some View { modifier(CardBackground()) }
    @available(*, deprecated, message: "Use group(padded: false)")
    func cardSurface(radius: CGFloat = BL.Radius.group) -> some View { modifier(CardBackground(radius: radius, padded: false)) }
    @available(*, deprecated, message: "Use .font(BLFont.label)")
    func blLabel() -> some View { modifier(BLLabelStyle()) }
    /// Weekday abbreviation look: caption, semibold, uppercase, tracked.
    func blWeekday() -> some View { modifier(BLWeekdayStyle()) }
    @available(*, deprecated, message: "The side stripe is gone; this draws nothing")
    func signatureTick() -> some View { self }
}

// MARK: Motion

/// Motion tokens (DESIGN.md, Motion). Each has a Reduce Motion form: fewer and gentler, never a hard cut.
/// Bounce exists only in `release`. Nothing outside `moment` and `draw` runs longer than 0.4 s, nothing eases
/// in and out, and the clock and the playhead never animate.
struct Motion {
    let reduce: Bool

    /// Fast start, long soft landing.
    private static func out(_ duration: Double) -> Animation { .timingCurve(0.23, 1, 0.32, 1, duration: duration) }

    /// Press down. Under Reduce Motion the view only dims; it does not scale.
    var pressIn: Animation { Self.out(0.12) }
    /// Press release.
    var pressOut: Animation { reduce ? .easeOut(duration: 0.12) : .spring(response: 0.28, dampingFraction: 1) }
    /// Colour, selection marks, numeric text, pause dim, progress band.
    var quick: Animation { Self.out(0.2) }
    /// The theme crossfade, a little slower than `quick` because the whole screen changes.
    var themeFade: Animation { Self.out(0.25) }
    /// Rows appearing and leaving, expanders, watch and Strava state, done, skip, ease.
    var layout: Animation { reduce ? .easeOut(duration: 0.2) : .spring(response: 0.35, dampingFraction: 1) }
    /// Onboarding step, week paging, player step change. Pair with `pageTransition(forward:)`.
    var page: Animation { reduce ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 1) }
    /// Setup finished, session complete, plan reveal. Stagger with `Motion.stagger` and rise by `Motion.rise`.
    var moment: Animation { reduce ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 1) }
    /// The chart filling on completion, on a leading mask.
    var draw: Animation { reduce ? .easeOut(duration: 0.2) : Self.out(0.5) }
    /// Only after a drag: carries the finger's speed and settles with a small overshoot.
    func release(velocity: CGFloat = 0) -> Animation {
        reduce ? .easeOut(duration: 0.2) : .interpolatingSpring(duration: 0.35, bounce: 0.15, initialVelocity: velocity)
    }

    /// Direction-aware page change: the new page comes in from the side it lives on, the old one leaves the other way.
    /// Under Reduce Motion it is a crossfade.
    func pageTransition(forward: Bool) -> AnyTransition {
        guard !reduce else { return .opacity }
        let distance: CGFloat = forward ? 24 : -24
        return .asymmetric(insertion: .offset(x: distance).combined(with: .opacity),
                           removal: .offset(x: -distance).combined(with: .opacity))
    }

    /// Delays of the four beats of a moment, in seconds.
    static let stagger: [Double] = [0, 0.06, 0.11, 0.15]
    /// How far a moment's elements rise as they arrive.
    static let rise: CGFloat = 12

    /// From before the redesign: the given animation, or none under Reduce Motion.
    @available(*, deprecated, message: "Use a Motion token: quick, layout, page, moment, draw")
    func animation(_ a: Animation) -> Animation? { reduce ? nil : a }
}

extension View {
    /// Scrolled content ends hard at the floating tab bar instead of ghosting through its glass.
    @ViewBuilder func bottomEdgeSolid() -> some View {
        if #available(iOS 26, *) { self.scrollEdgeEffectStyle(.hard, for: .bottom) } else { self }
    }
}
