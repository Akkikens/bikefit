import SwiftUI

/// Appearance: pick one of the three looks. Each tile is a small picture of that theme's plate in the phone's
/// current light or dark setting: its plate colour, a count in its display voice, three chart bars in its sport
/// colours and its signal. The chosen tile wears a ring in the accent and a check mark where the signal dot was.
struct AppearanceCard: View {
    /// False where the surrounding list already names the section.
    var showsHeading: Bool = true
    @ObservedObject private var themes = ThemeStore.shared
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            if showsHeading { SectionHeading("Appearance") }
            Group {
                if type.isAccessibilitySize {
                    VStack(spacing: BL.Space.l) { tiles }
                } else {
                    HStack(alignment: .top, spacing: BL.Space.m) { tiles }
                }
            }
            .sensoryFeedback(.selection, trigger: themes.theme)
        }
    }

    private var tiles: some View {
        ForEach(Theme.allCases) { theme in
            ThemeTile(theme: theme, selected: themes.theme == theme) {
                guard themes.theme != theme else { return }
                // The shell is rebuilt for the new colors. The screen keeps its place.
                ScrollMemory.shared.holdForRebuild()
                themes.theme = theme
            }
        }
    }
}

/// One theme drawn as its own plate, with its name under it.
private struct ThemeTile: View {
    var theme: Theme
    var selected: Bool
    var action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .footnote) private var plateHeight: CGFloat = 72
    @ScaledMetric(relativeTo: .footnote) private var countSize: CGFloat = 22
    @ScaledMetric(relativeTo: .footnote) private var markSize: CGFloat = 16

    var body: some View {
        let p = scheme == .dark ? theme.dark : theme.light
        let d = theme.dark
        let motion = Motion(reduce: reduceMotion)
        Button(action: action) {
            VStack(spacing: BL.Space.s) {
                ZStack(alignment: .topTrailing) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("40")
                            .font(BLFont.display(countSize, for: theme))
                            .foregroundStyle(Color(hex: p.onPlate))
                        Spacer(minLength: BL.Space.xs)
                        HStack(alignment: .bottom, spacing: 2) {
                            bar(d.swimFill, height: 0.45)
                            bar(d.bikeFill, height: 1)
                            bar(d.runFill, height: 0.7)
                        }
                        .frame(height: plateHeight * 0.26)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    // The signal dot becomes the check mark when this is the chosen look.
                    ZStack {
                        Circle().fill(Color(hex: p.signal)).frame(width: 8, height: 8)
                            .opacity(selected ? 0 : 1)
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: markSize, weight: .semibold))
                            .foregroundStyle(Color(hex: p.signal))
                            .opacity(selected ? 1 : 0)
                    }
                    .frame(width: markSize, height: markSize)
                    .padding(10)
                }
                .frame(height: plateHeight)
                .background(Color(hex: p.plate), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(4)
                .overlay {
                    // Always there, so choosing never moves anything: only its opacity changes.
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(BL.accent, lineWidth: 2)
                        .opacity(selected ? 1 : 0)
                }
                Text(theme.title)
                    .font(BLFont.label)
                    .foregroundStyle(selected ? BL.textPrimary : BL.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .animation(motion.quick, value: selected)
        }
        .buttonStyle(PressScaleStyle(scale: 0.97))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
    }

    private func bar(_ hex: UInt32, height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: theme.shape.block, style: .continuous)
            .fill(Color(hex: hex))
            .frame(height: plateHeight * 0.26 * height)
            .frame(maxWidth: .infinity)
    }
}
