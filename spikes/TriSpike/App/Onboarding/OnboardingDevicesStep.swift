import SwiftUI

/// Step 4: which devices the athlete wears, the Apple Health permission, and gear that changes the plan.
/// Rows are multi select. "Just my phone" stands alone.
struct OnboardingDevicesStep: View {
    @ObservedObject var setup: UserSetup
    @ObservedObject private var readiness = ReadinessCoordinator.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28

    private var textInset: CGFloat { BL.Space.rowH + glyphWidth + BL.Space.m }

    var body: some View {
        OBPage(title: "Your devices") {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    RowGroup(dividerInset: textInset, padded: false) {
                        ForEach(DeviceSelection.displayOrder) { device in
                            deviceRow(device)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
                    .animation(Motion(reduce: reduceMotion).layout, value: setup.data.devices)

                    VStack(alignment: .leading, spacing: BL.Space.s) {
                        OBNote(setup.canSendToWatch
                               ? "Each session will have a Send to watch button."
                               : "Sessions are followed on your phone, so there is no Send to watch button.")
                        OBNote("Pick everything you wear while you train. It decides how sessions reach you and where your sleep and heart data can come from. You can change it later under Learn and setup.")
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                            BetaBadge()
                            OBNote("Coming soon: a direct connection.")
                        }
                        .accessibilityElement(children: .combine)
                    }
                    .padding(.horizontal, BL.Space.rowH)
                }

                healthSection

                OBSection(heading: "Your gear") {
                    RowGroup(dividerInset: textInset) {
                        OBToggleRow(title: "I have a power meter on my bike",
                                    detail: "Bike sessions can use power in watts. Without one, they use how hard it feels, such as being able to say a short sentence.",
                                    symbol: "bolt.fill",
                                    isOn: $setup.data.hasPowerMeter)
                        OBToggleRow(title: "I have an indoor trainer",
                                    detail: "Lets TriSpike offer indoor rides for bad weather and short evenings.",
                                    symbol: "figure.indoor.cycle",
                                    isOn: $setup.data.hasTrainer)
                    }
                }
            }
        }
    }

    // MARK: Device rows

    /// One device: glyph, name and the mark. A chosen device opens to say what it gives you, so the list of six
    /// stays short enough to read at a glance. VoiceOver hears the description either way.
    private func deviceRow(_ device: DeviceChoice) -> some View {
        let selected = setup.data.devices.contains(device)
        return Button { setup.toggleDevice(device) } label: {
            HStack(alignment: .top, spacing: BL.Space.m) {
                Image(systemName: device.symbol)
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(BL.textPrimary)
                    .frame(width: glyphWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    let title = Text(device.title).font(BLFont.bodyEmphasis).foregroundStyle(BL.textPrimary)
                    if device.isBeta {
                        // Beside the name when it fits, under it when the text is large.
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) { title.fixedSize(); BetaBadge() }
                            VStack(alignment: .leading, spacing: BL.Space.xs) { title; BetaBadge() }
                        }
                    } else {
                        title
                    }
                    if selected {
                        Text(device.blurb).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                ChoiceMark(selected: selected)
            }
            .groupRow()
        }
        .buttonStyle(CardPressStyle(radius: 0))
        .sensoryFeedback(.selection, trigger: selected)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(device.isBeta ? "\(device.title), Beta" : device.title)
        .accessibilityValue(device.blurb)
        .accessibilityHint(device == .phoneOnly ? "Clears the other devices" : "Turns this device on or off")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : [.isButton])
    }

    // MARK: Apple Health

    private var healthSection: some View {
        OBSection(heading: "Apple Health") {
            Text(setup.data.hasRecoverySource ? Self.whyLine : Self.phoneOnlyLine)
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if setup.data.hasRecoverySource {
                JargonText(term: .hrv, label: "What is heart rate variability?", font: BLFont.secondary, ink: BL.textSecondary)
                    .padding(.vertical, BL.Space.xs)
                let asked = readiness.state.healthAsked
                let allow = Button {
                    Task {
                        if asked { await readiness.refresh() } else { await readiness.requestHealthAccess() }
                    }
                } label: {
                    Label(asked ? "Check for data again" : "Allow Apple Health access", systemImage: "heart.text.square")
                }
                // Asking is the main thing to do here until it has been asked once.
                if asked { allow.buttonStyle(SecondaryButtonStyle()) } else { allow.buttonStyle(PrimaryButtonStyle()) }
                if let result = Self.resultLine(asked: asked, status: readiness.status) {
                    OBNote(result)
                }
            }
        }
    }

    static let whyLine = "TriSpike reads your sleep, resting heart rate and heart rate variability from Apple Health, and saves the workouts you record with the phone player. It all stays on your phone. You choose what to share in the sheet that opens, and you can skip this and allow it later."
    static let phoneOnlyLine = "With just your phone there is no sleep or heart data to read. When you finish a session in the phone player, Apple Health asks if it can save the workout."

    /// What to say after the permission sheet. Health never says whether a read was allowed, so the line only reports what was found.
    static func resultLine(asked: Bool, status: ReadinessCoordinator.ReadStatus) -> String? {
        guard asked else { return nil }
        switch status {
        case .read(let nights) where nights > 0:
            return "Found \(nights) nights of data from your devices."
        case .read:
            return "No nights found yet. If you chose Don't Allow, you can turn it on in the Health app under Sharing."
        case .unavailable:
            return "Apple Health is not available on this device."
        case .failed:
            return "Apple Health could not be read just now. Try again later."
        case .idle, .reading:
            return nil
        }
    }
}

/// A small label for features that are still early: a quiet capsule, no outline.
struct BetaBadge: View {
    @Environment(\.colorSchemeContrast) private var contrast
    var body: some View {
        Text("Beta")
            .font(BLFont.label)
            .foregroundStyle(BL.textPrimary)
            .padding(.horizontal, BL.Space.s)
            .padding(.vertical, 2)
            .background(BL.controlFill, in: Capsule())
            .overlay {
                if contrast == .increased { Capsule().strokeBorder(BL.separatorHighContrast, lineWidth: 1) }
            }
            .accessibilityLabel("Beta")
    }
}
