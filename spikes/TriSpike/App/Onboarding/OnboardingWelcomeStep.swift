import SwiftUI

/// Step 0: what TriSpike is, shown the way the app shows it. A swim, a bike and a run drawn as charts on the
/// plate, then how it works in three plain rows. Not counted as a step.
struct OnboardingWelcomeStep: View {
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Text("Train for a triathlon, in plain words.")
                    .font(BLFont.screenTitle)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text("Free. Private. No account.")
                        .font(BLFont.title)
                        .foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Everything you enter stays on this iPhone.")
                        .font(BLFont.body)
                        .foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: BL.Space.m) {
                Plate {
                    VStack(spacing: BL.Space.l) {
                        ForEach(Sport.allCases) { sport in
                            HStack(alignment: .bottom, spacing: BL.Space.l) {
                                SportDisc(sport: sport, size: 36)
                                ProfileView(steps: Self.sample(sport), height: 40, onBlack: true)
                            }
                        }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("A swim, a bike and a run session drawn as charts")

                Text("TriSpike is a training plan for swim, bike and run. It tells you what to do each day, for how long, and how hard.")
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: BL.Space.gutter) {
                row(symbol: "flag.checkered",
                    title: "Pick a race",
                    text: "Sprint, Olympic or half iron. Choose a date, or build general fitness first if you have no race yet.")
                row(symbol: "calendar",
                    title: "Get a plan that fits your week",
                    text: "Tell us your hours and days. TriSpike spreads swim, bike and run sessions across them, with easier weeks built in.")
                row(symbol: "iphone",
                    title: "Follow it on your phone or watch",
                    text: "Each session shows what to do, for how long, and how hard it should feel. Wear a WHOOP, Garmin or any other band and it records while your phone guides you. Have an Apple Watch? You can send sessions to it too.")
            }

            Text("Three steps. Setup takes about 3 minutes, and you can change any answer later.")
                .font(BLFont.secondary)
                .foregroundStyle(BL.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, BL.Space.l)
    }

    private func row(symbol: String, title: String, text: String) -> some View {
        HStack(alignment: .top, spacing: BL.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(BL.textPrimary)
                .frame(width: glyphWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(BLFont.headline).foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Three sessions to draw

    /// Short made up sessions, only so the plate has something true to the app to draw: width is time, height is effort.
    static func sample(_ sport: Sport) -> [PlanStep] {
        func step(_ kind: StepKind, _ minutes: Double, _ level: Int, group: Int? = nil) -> PlanStep {
            PlanStep(sport: sport, kind: kind, name: "", seconds: minutes * 60, level: level, group: group)
        }
        switch sport {
        case .swim:
            // Warm up, six repeats with a rest at the wall, cool down.
            var steps = [step(.warm, 5, 1)]
            for _ in 0..<6 {
                steps.append(step(.work, 2, 4, group: 1))
                steps.append(step(.recovery, 0.6, 1, group: 1))
            }
            steps.append(step(.cool, 4, 1))
            return steps
        case .bike:
            // Warm up, three long blocks.
            var steps = [step(.warm, 10, 1)]
            for i in 0..<3 {
                steps.append(step(.work, 12, 3, group: 1))
                if i < 2 { steps.append(step(.recovery, 3, 1, group: 1)) }
            }
            steps.append(step(.cool, 6, 1))
            return steps
        case .run:
            // Run and walk repeats.
            var steps = [step(.warm, 4, 1)]
            for _ in 0..<6 {
                steps.append(step(.work, 3, 2, group: 1))
                steps.append(step(.recovery, 1, 1, group: 1))
            }
            return steps
        }
    }
}
