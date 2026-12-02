import SwiftUI

/// Step 3: where you start. Three plain questions, no wrong answers. They decide how gentle the first weeks are.
struct OnboardingStartStep: View {
    @ObservedObject var setup: UserSetup

    private var point: StartingPoint { setup.data.startingPoint }

    var body: some View {
        OBPage(title: "Where you start",
               why: "Three quick questions so the first weeks match your body today. There are no wrong answers, and nobody sees them.") {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                ForEach(StartQuestion.allCases) { question in
                    questionBlock(question)
                }
                result
            }
        }
    }

    private func questionBlock(_ q: StartQuestion) -> some View {
        OBSection(heading: q.title, sport: q.sport) {
            Text(q.prompt)
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, BL.Space.xs)
            RowGroup {
                ForEach(StartAbility.allCases) { ability in
                    ChoiceRow(selected: point.ability(q) == ability, title: q.answer(ability)) { choose(q, ability) }
                }
            }
        }
    }

    private func choose(_ q: StartQuestion, _ ability: StartAbility) {
        var p = point
        switch q { case .swim: p.swim = ability; case .bike: p.bike = ability; case .run: p.run = ability }
        setup.data.startingPoint = p
    }

    /// What the answers mean for the plan, in full, at the end of the page. The pinned line above the button
    /// carries the short version while the questions are being answered.
    private var result: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            SectionHeading(point.headline)
            Text(point.detail)
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(point.helpLines, id: \.self) { line in
                Text(line).font(BLFont.body).foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let note = setup.data.gentleRaceNote {
                Text(note).font(BLFont.bodyEmphasis).foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(setup.data.gentleRaceAlternatives.reversed()) { race in
                    Button("Choose \(race.title)") { setup.data.raceChoice = race }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                        .accessibilityHint("Changes your race to \(race.title)")
                }
            }
            if point.anyAnswered {
                JargonText(term: .base, label: "What is a base phase?", font: BLFont.caption, ink: BL.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    /// The result in one compact line, pinned above the Next button. It keeps two lines of room so the bar
    /// never changes height as answers come in.
    struct ResultLine: View {
        var point: StartingPoint
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @ScaledMetric(relativeTo: .subheadline) private var twoLines: CGFloat = 40

        private var text: String {
            guard point.anyAnswered else { return "Answer any of the questions above. Without an answer the plan follows the experience you picked." }
            return point.headline + "."
        }

        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                if point.anyAnswered {
                    Image(systemName: point.needsGentleStart ? "leaf" : "checkmark.circle")
                        .font(BLFont.secondary.weight(.semibold))
                        .foregroundStyle(BL.textPrimary)
                        .accessibilityHidden(true)
                }
                Text(text)
                    .font(point.anyAnswered ? BLFont.secondary.weight(.semibold) : BLFont.secondary)
                    .foregroundStyle(point.anyAnswered ? BL.textPrimary : BL.textSecondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: twoLines, alignment: .leading)
            .animation(Motion(reduce: reduceMotion).quick, value: text)
            .accessibilityElement(children: .combine)
        }
    }
}

private extension StartQuestion {
    var sport: Sport {
        switch self { case .swim: .swim; case .bike: .bike; case .run: .run }
    }
}
