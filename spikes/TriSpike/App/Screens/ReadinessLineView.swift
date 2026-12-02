import SwiftUI

/// The readiness line on Today: how last night compares with the athlete's usual, in plain words. It never tells the
/// athlete to rest and never names a cause. One row on the canvas; a tap opens the detail in place. When a session
/// was eased the row opens by itself, so the one tap that puts the planned session back is never hidden.
struct ReadinessLineView: View {
    var model: ReadinessLineModel
    var onKeep: () -> Void

    @State private var expanded: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var glyphWidth: CGFloat = 24

    init(model: ReadinessLineModel, onKeep: @escaping () -> Void) {
        self.model = model
        self.onKeep = onKeep
        _expanded = State(initialValue: model.offersKeep)
    }

    /// The status colour is paired with the words beside it, never the only carrier.
    private var ink: Color {
        switch model.tone {
        case .neutral: BL.textSecondary
        case .steady: BL.success
        case .notice: BL.warning
        }
    }

    private var hasMore: Bool { model.detail != nil || model.mentionsHRV || model.offersKeep }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            if hasMore {
                Button {
                    withAnimation(Motion(reduce: reduceMotion).layout) { expanded.toggle() }
                } label: {
                    row
                        // 44 pt tap height without changing the layout.
                        .padding(.vertical, BL.Space.m)
                        .contentShape(Rectangle())
                        .padding(.vertical, -BL.Space.m)
                }
                .buttonStyle(PressScaleStyle(scale: 1))
                .accessibilityLabel(model.headline)
                .accessibilityValue(expanded ? (model.detail ?? "details shown") : "details hidden")
                .accessibilityHint(expanded ? "Hides the details" : "Shows the details")
            } else {
                row.accessibilityElement(children: .combine)
            }
            if expanded && hasMore {
                more.transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .onChange(of: model.offersKeep) { _, offers in
            if offers { withAnimation(Motion(reduce: reduceMotion).layout) { expanded = true } }
        }
    }

    private var row: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
            Image(systemName: model.symbol)
                .font(BLFont.headline)
                .foregroundStyle(ink)
                .frame(width: glyphWidth, alignment: .leading)
                .accessibilityHidden(true)
            Text(model.headline)
                .font(BLFont.headline)
                .foregroundStyle(BL.textPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if hasMore {
                Image(systemName: "chevron.down")
                    .font(BLFont.caption.weight(.semibold))
                    .foregroundStyle(BL.textSecondary)
                    .rotationEffect(.degrees(expanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
        }
    }

    private var more: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            if let detail = model.detail {
                Text(detail)
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.mentionsHRV {
                JargonText(term: .hrv, label: "What is heart rate variability?", font: BLFont.secondary, ink: BL.textSecondary)
            }
            if model.offersKeep {
                Button(action: onKeep) {
                    Label(ReadinessPlainCopy.keepButtonTitle, systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(SecondaryButtonStyle(compact: true))
                .padding(.top, BL.Space.xs)
                .accessibilityHint("Puts your original session back on today")
            }
        }
        .padding(.leading, glyphWidth + BL.Space.s)
    }
}
