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
    /// A short accent tick on the leading edge of the hero card (Voltage).
    var signatureTick: UInt32?
    /// A 0.5 pt highlight along the top edge of dark cards, and a thin rule after section kickers (Midnight Plum).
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
                success: 0x0F6B3A, warning: 0x9A4A00, destructive: 0xC0262D)
        case .tideline:
            return ThemePalette(
                background: 0xE8EDF1, surface: 0xF8FAFB, surfaceElevated: 0xFFFFFF,
                separator: 0xC9D3DB, separatorHighContrast: 0x5B6B78,
                textPrimary: 0x0E1A22, textSecondary: 0x435360, textSecondaryHighContrast: 0x0E1A22,
                accent: 0x0A5568, onAccent: 0xFFFFFF,
                swimInk: 0x0A5FA5, swimFill: 0x1F7FD0, bikeInk: 0x8A4F00, bikeFill: 0xB36A00, runInk: 0xA3265B, runFill: 0xBF3070,
                brickInk: 0x5A3EA6, brickFill: 0x7557C7, strengthInk: 0x4F5B1A, strengthFill: 0x6B7A22,
                success: 0x1B6B3F, warning: 0x914A00, destructive: 0xB3261E)
        case .midnightPlum:
            return ThemePalette(
                background: 0xF1EEF6, surface: 0xFBFAFD, surfaceElevated: 0xFFFFFF,
                separator: 0xCFC8DB, separatorHighContrast: 0x6F6580,
                textPrimary: 0x1A1423, textSecondary: 0x5A5068, textSecondaryHighContrast: 0x1A1423,
                accent: 0x4A2A82, onAccent: 0xF6F1FF,
                swimInk: 0x0D5F96, swimFill: 0x1F7DC0, bikeInk: 0x7A5200, bikeFill: 0xB07800, runInk: 0x0A6A3A, runFill: 0x12875F,
                brickInk: 0xA02A55, brickFill: 0xC23A6C, strengthInk: 0x4A5560, strengthFill: 0x667380,
                success: 0x1E6B45, warning: 0x94430F, destructive: 0xB3261E)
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
                success: 0x4FE08A, warning: 0xFFB02E, destructive: 0xFF6B63)
        case .tideline:
            return ThemePalette(
                background: 0x0D1317, surface: 0x151C22, surfaceElevated: 0x1E272F,
                separator: 0x2B363F, separatorHighContrast: 0x8796A3,
                textPrimary: 0xEAF0F4, textSecondary: 0x9DAAB6, textSecondaryHighContrast: 0xEAF0F4,
                accent: 0x7FD3E0, onAccent: 0x0D1317,
                swimInk: 0x6BC1FF, swimFill: 0x3AA3F0, bikeInk: 0xFFC25A, bikeFill: 0xF2A93B, runInk: 0xFF8FA8, runFill: 0xF0688A,
                brickInk: 0xBBA6F5, brickFill: 0x9A82E8, strengthInk: 0xC9D66B, strengthFill: 0xA9B845,
                success: 0x5FD68D, warning: 0xF5A94A, destructive: 0xFF7A70)
        case .midnightPlum:
            return ThemePalette(
                background: 0x140F1A, surface: 0x1D1625, surfaceElevated: 0x281F32,
                separator: 0x3A2F47, separatorHighContrast: 0x9A8EAD,
                textPrimary: 0xF1ECF6, textSecondary: 0xB1A6BE, textSecondaryHighContrast: 0xF1ECF6,
                accent: 0xCDA8F5, onAccent: 0x140F1A,
                swimInk: 0x86C8F5, swimFill: 0x3C9BE0, bikeInk: 0xF4C45A, bikeFill: 0xE3A62C, runInk: 0x5FD3A8, runFill: 0x2FB88A,
                brickInk: 0xFF9DB8, brickFill: 0xEE6E93, strengthInk: 0xB8C4CF, strengthFill: 0x8C9AA8,
                success: 0x6FD09A, warning: 0xF2A650, destructive: 0xF47B72)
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
        }
    }
    private init() {}
}

// MARK: Tokens

/// Design tokens (docs/design/brickline-design.md section 2). Every value resolves from the active theme.
enum BL {
    // Surfaces
    static var background: Color { color(\.background) }
    static var surface: Color { color(\.surface) }
    static var surfaceElevated: Color { color(\.surfaceElevated) }
    static var separator: Color { color(\.separator, highContrast: \.separatorHighContrast) }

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

    // Status (warning is text only)
    static var success: Color { color(\.success) }
    static var warning: Color { color(\.warning) }
    static var destructive: Color { color(\.destructive) }

    /// The signature mark of a theme, when it has one.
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

    // Spacing
    enum Space {
        static let xs: CGFloat = 4, s: CGFloat = 8, m: CGFloat = 12, l: CGFloat = 16, xl: CGFloat = 24, xxl: CGFloat = 32, xxxl: CGFloat = 48
        static let gutter: CGFloat = 20
        static let cardPadding: CGFloat = 16
        static let cardGap: CGFloat = 12
        static let sectionGap: CGFloat = 24
    }

    // Radii come from the active theme.
    enum Radius {
        static var card: CGFloat { Theme.active.shape.card }
        /// Large cards (the hero tiles) sit a little rounder than a plain card.
        static var largeCard: CGFloat { Theme.active.shape.card + 4 }
        static var chip: CGFloat { Theme.active.shape.chip }
        static var button: CGFloat { Theme.active.shape.button }
        /// Radius of the single primary action: a full height pill where the theme asks for it.
        static var primaryButton: CGFloat { Theme.active.shape.pillPrimary ? 25 : Theme.active.shape.button }
        static var sheet: CGFloat { Theme.active.shape.sheet }
        static var block: CGFloat { Theme.active.shape.block }
        static var plate: CGFloat { Theme.active.shape.plate }
    }

    /// Shape of a sport chip.
    static var chipShape: AnyShape {
        Theme.active.shape.capsuleChip ? AnyShape(Capsule()) : AnyShape(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous))
    }

    /// Card edge width: hairline normally, 1 pt under Increase Contrast (spec section 6).
    static func edgeWidth(_ contrast: ColorSchemeContrast) -> CGFloat {
        contrast == .increased ? 1 : 0.5
    }

    private static func color(_ kp: KeyPath<ThemePalette, UInt32>, highContrast: KeyPath<ThemePalette, UInt32>? = nil) -> Color {
        let light = Theme.active.light, dark = Theme.active.dark
        return Color(uiColor: UIColor { traits in
            let p = traits.userInterfaceStyle == .dark ? dark : light
            if traits.accessibilityContrast == .high, let hc = highContrast { return UIColor(hex: p[keyPath: hc]) }
            return UIColor(hex: p[keyPath: kp])
        })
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

/// Typography (section 3): system fonts only. Each theme sets how loud its numerals and labels are.
enum BLFont {
    private static var type: ThemeType { Theme.active.type }

    static var sessionName: Font {
        switch type.display {
        case .expandedHeavy: return Font.title2.weight(.bold)
        case .expandedBold: return Font.title2.weight(.semibold)
        case .serif: return Font.system(.title2, design: .serif, weight: .semibold)
        }
    }
    static var purpose: Font {
        type.display == .serif ? Font.system(.title3, design: .serif).italic() : Font.title3
    }
    static var largeValue: Font {
        switch type.display {
        case .expandedHeavy: return Font.title.weight(.bold).monospacedDigit()
        case .expandedBold: return Font.title.weight(.semibold).monospacedDigit()
        case .serif: return Font.system(.title, design: .serif, weight: .semibold).monospacedDigit()
        }
    }
    static var readoutValue: Font {
        switch type.display {
        case .expandedHeavy: return Font.title3.weight(.bold).monospacedDigit()
        case .expandedBold: return Font.title3.weight(.semibold).monospacedDigit()
        case .serif: return Font.system(.title3, design: .serif, weight: .medium).monospacedDigit()
        }
    }
    static var rowNumeral: Font { Font.body.weight(.medium).monospacedDigit() }
    /// Labels. Use `.blLabel()` on a view to also get the theme's letter case and tracking.
    static var label: Font {
        let base = Font.footnote.weight(type.labelUppercase ? .heavy : .semibold)
        return type.labelSmallCaps ? base.lowercaseSmallCaps() : base
    }
    /// Units keep their case: m is meters, M is not. Small caps are for labels and words only.
    static var unit: Font { Font.footnote.weight(.semibold) }
    static var meta: Font { Font.subheadline }
    static var arcCountdown: Font {
        switch type.display {
        case .expandedHeavy: return Font.title.weight(.heavy).width(.expanded).monospacedDigit()
        case .expandedBold: return Font.title.weight(.bold).width(.expanded).monospacedDigit()
        case .serif: return Font.system(.title, design: .rounded, weight: .heavy).monospacedDigit()
        }
    }
    static var labMono: Font { Font.footnote.monospaced() }
    static func hero(_ size: CGFloat) -> Font {
        switch type.display {
        case .expandedHeavy: return Font.system(size: size, weight: .heavy).width(.expanded).monospacedDigit()
        case .expandedBold: return Font.system(size: size, weight: .bold).width(.expanded).monospacedDigit()
        case .serif: return Font.system(size: size, weight: .semibold, design: .serif).monospacedDigit()
        }
    }
    static var labelUppercase: Bool { type.labelUppercase }
    static var labelTracking: CGFloat { type.labelTracking }
}

/// Section kickers and small labels: the theme's font, letter case and tracking.
struct BLLabelStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(BLFont.label)
            .textCase(BLFont.labelUppercase ? .uppercase : nil)
            .tracking(BLFont.labelTracking)
    }
}

/// A short accent tick on the leading edge, for themes that have a signature (Voltage). Nothing for the others.
struct SignatureTick: ViewModifier {
    func body(content: Content) -> some View {
        content.overlay(alignment: .leading) {
            if let tick = BL.signature {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(tick)
                    .frame(width: 3)
                    .padding(.vertical, BL.Space.l)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Card surface: solid. Light cards get a hairline; dark cards rely on being lighter than the background,
/// except under Increase Contrast, where every card gets a 1 pt separatorHC edge.
/// `radius` and `padded` let the week strip and the watch card share the same rule.
struct CardBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var radius: CGFloat = BL.Radius.card
    var padded: Bool = true
    func body(content: Content) -> some View {
        content
            .padding(padded ? BL.Space.cardPadding : 0)
            .background(BL.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                if scheme == .light || contrast == .increased {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .strokeBorder(BL.separator, lineWidth: BL.edgeWidth(contrast))
                }
            }
            .overlay(alignment: .top) {
                // Midnight Plum: a 0.5 pt lit edge along the top of dark cards.
                if scheme == .dark, Theme.active.shape.editorialDetails {
                    Rectangle().fill(BL.separator).frame(height: 0.5).padding(.horizontal, radius * 0.6)
                        .accessibilityHidden(true)
                }
            }
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
    /// Card surface without the default padding, for components that pad themselves.
    func cardSurface(radius: CGFloat = BL.Radius.card) -> some View { modifier(CardBackground(radius: radius, padded: false)) }
    /// Label look of the active theme (font, letter case, tracking).
    func blLabel() -> some View { modifier(BLLabelStyle()) }
    /// Leading accent tick of themes that have one.
    func signatureTick() -> some View { modifier(SignatureTick()) }
}

/// Motion that respects Reduce Motion (section 7).
struct Motion {
    let reduce: Bool
    func animation(_ a: Animation) -> Animation? { reduce ? nil : a }
}

extension View {
    /// Scrolled content ends hard at the floating tab bar instead of ghosting through its glass.
    @ViewBuilder func bottomEdgeSolid() -> some View {
        if #available(iOS 26, *) { self.scrollEdgeEffectStyle(.hard, for: .bottom) } else { self }
    }
}
