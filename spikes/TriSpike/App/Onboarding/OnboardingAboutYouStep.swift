import SwiftUI

/// Step 2: experience, hours per week, training days, pool days.
struct OnboardingAboutYouStep: View {
    @ObservedObject var setup: UserSetup
    @State private var showMinimumNote = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .largeTitle) private var hoursSize: CGFloat = 56
    /// Room for the longest note about the hours, so stepping never moves what is under it.
    @ScaledMetric(relativeTo: .footnote) private var hoursNoteHeight: CGFloat = 72

    var body: some View {
        OBPage(title: "Your week",
               why: "Your experience and your free time decide how much training fits in your week.") {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                experience
                hours
                trainingDays
                poolDays
            }
        }
    }

    // MARK: Experience

    private var experience: some View {
        OBSection(heading: "Your experience") {
            RowGroup {
                ForEach(ExperienceChoice.allCases) { level in
                    ChoiceRow(selected: setup.data.experience == level, title: level.title, detail: level.blurb) {
                        setup.data.experience = level
                    }
                }
            }
            OBNote("Pick the easier option if you are unsure. You can change it later.")
                .padding(.horizontal, BL.Space.rowH)
        }
    }

    // MARK: Hours

    private var hours: some View {
        let value = setup.data.hoursPerWeek
        let stepper = Stepper("Hours you can train each week", value: $setup.data.hoursPerWeek, in: HoursStepper.range)
            .labelsHidden()
            .accessibilityValue("\(value) hours per week")
            .accessibilityHint("Plans run from \(HoursStepper.range.lowerBound) to \(HoursStepper.range.upperBound) hours.")
        let numeral = HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
            Text("\(value)")
                .font(BLFont.display(min(hoursSize, 84)))
                .tracking(BLFont.displayTracking)
                .foregroundStyle(BL.textPrimary)
                .contentTransition(.numericText(value: Double(value)))
                .animation(Motion(reduce: reduceMotion).quick, value: value)
            Text("hours per week")
                .font(BLFont.unit)
                .foregroundStyle(BL.textSecondary)
        }
        .accessibilityHidden(true)

        return OBSection(heading: "Time you can train") {
            Group {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: BL.Space.m) { numeral; stepper }
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    HStack(alignment: .center, spacing: BL.Space.m) {
                        numeral
                        Spacer(minLength: BL.Space.s)
                        stepper
                    }
                }
            }
            .group()
            // A tick for each hour, and a firmer one when the end of the range is reached.
            .sensoryFeedback(trigger: value) { _, now in
                now == HoursStepper.range.lowerBound || now == HoursStepper.range.upperBound ? .warning : .selection
            }
            VStack(alignment: .leading, spacing: BL.Space.xs) {
                OBNote(hoursNote)
                OBNote("Plans run from 3 to 16 hours per week.")
            }
            .padding(.horizontal, BL.Space.rowH)
            .frame(minHeight: hoursNoteHeight, alignment: .top)
        }
    }

    /// A plain note on what is realistic for this race.
    private var hoursNote: String {
        let h = setup.data.hoursPerWeek
        let race = setup.data.raceChoice
        if setup.data.isGentleStart && h > StartingPoint.gentleHoursCap {
            return "Your plan will start with up to \(StartingPoint.gentleHoursCap) hours a week, because you are new to training. More time is not better when your body is just getting used to it."
        }
        if h < race.obHoursFloor {
            return "\(h) hours is on the light side for \(race.obRacePhrase). It can still work. The plan keeps to the essentials, and you may finish slower than you hoped."
        }
        if h > race.obHoursCeiling {
            return "That is more than most people need for \(race.obRacePhrase). A steady plan you can keep up beats a bigger one you drop."
        }
        return "A realistic amount for most people training for \(race.obRacePhrase). Pick the hours you can keep up on a normal week, not your best week."
    }

    // MARK: Days

    private var trainingDays: some View {
        OBSection(heading: "Days you can train") {
            OBDayChips(selected: setup.data.trainingDays, onTap: toggleTraining)
                .padding(.top, BL.Space.xs)
            OBNote(showMinimumNote
                   ? "Keep at least 1 day selected so there is something to plan around."
                   : "Pick every day you could train. TriSpike will not use all of them, and it keeps some days free.")
        }
    }

    private var poolDays: some View {
        OBSection(heading: "Days you can get to a pool") {
            OBDayChips(selected: setup.data.poolDays, enabled: setup.data.trainingDays, onTap: togglePool)
                .padding(.top, BL.Space.xs)
            OBNote(setup.data.poolDays.isEmpty
                   ? "No pool days picked. You will still get 1 swim a week, so pick a day if you can."
                   : "Swims are placed on these days. Only days you can train are available here.")
        }
    }

    private func toggleTraining(_ day: Int) {
        if setup.data.trainingDays.contains(day) {
            guard setup.data.trainingDays.count > 1 else {
                showMinimumNote = true
                return
            }
            setup.data.trainingDays.remove(day)
            setup.data.poolDays.remove(day)
        } else {
            setup.data.trainingDays.insert(day)
        }
        showMinimumNote = false
    }

    private func togglePool(_ day: Int) {
        guard setup.data.trainingDays.contains(day) else { return }
        if setup.data.poolDays.contains(day) {
            setup.data.poolDays.remove(day)
        } else {
            setup.data.poolDays.insert(day)
        }
    }
}

/// The weekly hours control as plain values: the range a plan can be built for and one step inside it.
enum HoursStepper {
    static let range = 3...16

    /// The hours after one step up or down. A step past either end stays at the end.
    static func stepped(_ hours: Int, by delta: Int) -> Int {
        min(range.upperBound, max(range.lowerBound, hours + delta))
    }
}
