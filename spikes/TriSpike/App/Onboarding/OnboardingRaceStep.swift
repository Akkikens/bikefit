import SwiftUI

/// Step 1: pick a race distance, a date and an optional name, with a live read on the lead time.
struct OnboardingRaceStep: View {
    @ObservedObject var setup: UserSetup
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.obInSheet) private var inSheet
    /// Room for the longest race description, so picking another race never moves the rows under it.
    @ScaledMetric(relativeTo: .footnote) private var blurbHeight: CGFloat = 54

    private var weeks: Int { OBPlan.weeksUntil(setup.data.raceDate) }

    var body: some View {
        OBPage(title: "Your race",
               why: "The distance and the date decide how long your plan is and how it ramps up.") {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    RowGroup {
                        ForEach(RaceChoice.allCases) { race in
                            ChoiceRow(selected: setup.data.raceChoice == race, title: race.title, detail: race.summary) {
                                setup.data.raceChoice = race
                            }
                        }
                    }
                    // The picked race says more about itself here, so the list stays short.
                    OBNote("\(setup.data.raceChoice.blurb) Most plans run \(setup.data.raceChoice.typicalWeeks).")
                        .padding(.horizontal, BL.Space.rowH)
                        .frame(minHeight: blurbHeight, alignment: .top)
                }

                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    RowGroup {
                        OBToggleRow(title: "I have no race yet",
                                    detail: "Skip the date. You get 12 weeks of mostly easy training to start with.",
                                    isOn: $setup.data.noRaceYet)
                        if !setup.data.noRaceYet {
                            DatePicker("Race date", selection: $setup.data.raceDate, in: OBPlan.dateRange, displayedComponents: .date)
                                .font(BLFont.body)
                                .foregroundStyle(BL.textPrimary)
                                .tint(BL.accent)
                            TextField("Race name (optional)", text: $setup.data.raceName)
                                .font(BLFont.body)
                                .foregroundStyle(BL.textPrimary)
                                .textInputAutocapitalization(.words)
                                .submitLabel(.done)
                        }
                    }
                    VStack(alignment: .leading, spacing: BL.Space.xs) {
                        if setup.data.noRaceYet {
                            OBNote("You can pick a race later. The distance you chose above is the one you are working toward.")
                        } else if weeks < 1 {
                            // In the flow the warning sits right above the button it disables.
                            if inSheet { TooCloseWarning() }
                        } else {
                            OBNote(Self.feedback(setup.data))
                        }
                        JargonText(term: .base, label: "What is a base phase?", font: BLFont.caption, ink: BL.textSecondary)
                    }
                    .padding(.horizontal, BL.Space.rowH)
                }
                .animation(Motion(reduce: reduceMotion).layout, value: setup.data.noRaceYet)
            }
        }
        .onAppear {
            // A date saved long ago may now be in the past. Move it to the earliest allowed day.
            let earliest = OBPlan.dateRange.lowerBound
            if setup.data.raceDate < earliest { setup.data.raceDate = earliest }
        }
    }

    /// A race date closer than a week cannot carry a plan.
    static func dateTooClose(_ data: SetupData) -> Bool {
        !data.noRaceYet && OBPlan.weeksUntil(data.raceDate) < 1
    }

    static let tooClose = "Your race is less than 1 week away. That is too close for a plan. Pick a later date to go on, or train without a race date."

    /// Live read on the lead time, in plain words.
    static func feedback(_ data: SetupData) -> String {
        let w = OBPlan.weeksUntil(data.raceDate)
        let race = data.raceChoice
        let range = race.obWeeksRange
        if w < 1 { return tooClose }
        let away = "\(OBFormat.plural(w, "week", "weeks")) away"
        if w < range.lowerBound {
            var text = "Only \(away): the plan will be short and focused."
            if w < range.lowerBound - 3 && race != .sprint { text += " A shorter race may fit better." }
            return text
        }
        if w > 24 {
            return "\(away): plenty of time. Your plan covers the last 24 weeks before race day."
        }
        if w > range.upperBound {
            return "\(away): plenty of time, so the plan has a long, easy start."
        }
        return "\(away): a good fit for \(race.obPlanPhrase)."
    }

    /// Too close for a plan: said as a warning, where the way on is blocked.
    struct TooCloseWarning: View {
        var body: some View {
            Label(OnboardingRaceStep.tooClose, systemImage: "exclamationmark.triangle")
                .font(BLFont.secondary.weight(.medium))
                .foregroundStyle(BL.warning)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
