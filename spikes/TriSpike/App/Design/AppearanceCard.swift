import SwiftUI

/// Learn > Appearance: pick one of the three looks. Each row shows a small live swatch drawn from that theme's own colors,
/// in the phone's current light or dark setting.
struct AppearanceCard: View {
    @ObservedObject private var themes = ThemeStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: "Appearance")
            VStack(spacing: 0) {
                ForEach(Array(Theme.allCases.enumerated()), id: \.element) { index, theme in
                    if index > 0 { Divider().overlay(BL.separator) }
                    row(theme)
                }
            }
            .card()
        }
    }

    private func row(_ theme: Theme) -> some View {
        let selected = themes.theme == theme
        return Button {
            guard themes.theme != theme else { return }
            // The shell is rebuilt for the new colors. The screen keeps its place.
            ScrollMemory.shared.holdForRebuild()
            themes.theme = theme
        } label: {
            HStack(spacing: BL.Space.m) {
                ThemeSwatch(theme: theme)
                Text(theme.title)
                    .font(.headline)
                    .foregroundStyle(BL.textPrimary)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(selected ? BL.accent : BL.textSecondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.98, haptic: false))
        .sensoryFeedback(.selection, trigger: selected) { _, now in now }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
    }
}

/// A tiny picture of a theme: its background, a card, the accent as a button, and the three sport colors.
struct ThemeSwatch: View {
    var theme: Theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let p = scheme == .dark ? theme.dark : theme.light
        let shape = theme.shape
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: shape.card * 0.6, style: .continuous).fill(Color(hex: p.background))
            VStack(alignment: .leading, spacing: 4) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color(hex: p.surface))
                    .overlay(RoundedRectangle(cornerRadius: 2, style: .continuous).strokeBorder(Color(hex: p.separator), lineWidth: 0.5))
                    .overlay(alignment: .leading) {
                        HStack(spacing: 2) {
                            Circle().fill(Color(hex: p.swimFill))
                            Circle().fill(Color(hex: p.bikeFill))
                            Circle().fill(Color(hex: p.runFill))
                        }
                        .frame(height: 6)
                        .padding(.leading, 4)
                    }
                    .frame(height: 14)
                RoundedRectangle(cornerRadius: shape.pillPrimary ? 4 : 2, style: .continuous)
                    .fill(Color(hex: p.accent))
                    .frame(width: 26, height: 7)
            }
            .padding(5)
        }
        .frame(width: 56, height: 40)
        .overlay(RoundedRectangle(cornerRadius: shape.card * 0.6, style: .continuous).strokeBorder(BL.separator, lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}
