import SwiftUI

/// Step 5, the payoff: the plan built from the answers. The plate holds the race, the weeks and the first week
/// drawn as charts; under it the numbers, the season, the reasoning and the effort numbers. In first setup the
/// safety note closes the page, right above the button that confirms it.
struct OnboardingPlanStep: View {
    @ObservedObject var setup: UserSetup
    /// True when answers are being changed after setup: the safety note was confirmed long ago and is left out.
    var editing = false

    @State private var arrived = false
    @State private var showNumbers = false
    @State private var showWhy = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .largeTitle) private var weeksSize: CGFloat = 56
    @ScaledMetric(relativeTo: .caption2) private var glyphSize: CGFloat = 13
    @ScaledMetric(relativeTo: .footnote) private var segment: CGFloat = 14

    private var data: SetupData { setup.data }
    private var model: EngineModel { OBPlan.model(data) }
    private var weeks: Int { model.totalWeeks }
    private var sessions: Int { model.sessionsPerWeek }
    private var hoursText: String {
        let h = model.hoursPerWeek
        return h == h.rounded() ? String(Int(h)) : String(format: "%.1f", h)
    }
    private var phases: [OBPhase] { OBPlan.phases(for: data) }
    private var firstWeek: [OBFirstWeekItem] { OBPlan.firstWeek(data) }
    private var motion: Motion { Motion(reduce: reduceMotion) }

    var body: some View {
        OBPage(title: "Your plan",
               why: "Built on this phone from your answers. It can shift a little as you train.") {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                VStack(alignment: .leading, spacing: BL.Space.gutter) {
                    plate.arriving(arrived, beat: 0, motion: motion)
                    readouts.arriving(arrived, beat: 2, motion: motion)
                }
                phaseSection.arriving(arrived, beat: 3, motion: motion)
                reasoning
                numbersRow
                if !editing { OnboardingSafetyStep() }
            }
        }
        .onAppear { arrived = true }
        .sheet(isPresented: $showNumbers) { EffortNumbersSheet(setup: setup) }
    }

    // MARK: Plate: the race, the weeks, the first week

    private var raceTitle: String {
        let name = data.raceName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? data.raceChoice.title : name
    }

    /// What follows the big number of weeks.
    private var weeksLine: String {
        if data.noRaceYet { return "week start, with no race date yet" }
        let date = data.raceDate.formatted(.dateTime.month(.wide).day())
        // A race further away than the plan is long: the plan covers the last weeks before it.
        return OBPlan.weeksUntil(data.raceDate) > weeks ? "week plan for \(date)" : "weeks to \(date)"
    }

    private var plate: some View {
        Plate {
            VStack(alignment: .leading, spacing: BL.Space.l) {
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text(raceTitle)
                        .font(BLFont.heading)
                        .foregroundStyle(BL.onPlate)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) { weeksNumeral; weeksCaption.lineLimit(2) }
                        VStack(alignment: .leading, spacing: 0) { weeksNumeral; weeksCaption }
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(data.noRaceYet
                                    ? "\(raceTitle). A \(weeks) week start, with no race date yet"
                                    : "\(raceTitle), \(data.raceDate.formatted(.dateTime.day().month(.wide).year())). \(weeks) weeks")
                .accessibilityAddTraits(.isHeader)

                firstWeekColumns

                Text(firstWeekNote)
                    .font(BLFont.caption)
                    .foregroundStyle(BL.onPlateSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var weeksNumeral: some View {
        Text("\(weeks)")
            .font(BLFont.display(min(weeksSize, 84)))
            .tracking(BLFont.displayTracking)
            .foregroundStyle(BL.onPlate)
            .lineLimit(1)
            .fixedSize()
    }

    private var weeksCaption: some View {
        Text(weeksLine)
            .font(BLFont.heading)
            .foregroundStyle(BL.onPlateSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The first week as seven columns, Monday first: weekday, the session as a small chart, its sport.
    /// A rest day is a weekday with nothing under it. At accessibility sizes the week is a list.
    @ViewBuilder private var firstWeekColumns: some View {
        let items = firstWeek
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                ForEach(items) { item in
                    HStack(alignment: .center, spacing: BL.Space.m) {
                        SportDisc(sport: item.sport, size: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(OBDays.short(item.day)).blWeekday().foregroundStyle(BL.onPlateSecondary)
                            Text(item.name).font(BLFont.body).foregroundStyle(BL.onPlate)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(OBDays.full(item.day)), \(item.name), \(item.minutes) minutes")
                }
            }
        } else {
            HStack(alignment: .top, spacing: BL.Space.xs) {
                ForEach(OBDays.order, id: \.self) { day in
                    dayColumn(day, items: items.filter { $0.day == day })
                        .frame(maxWidth: .infinity)
                }
            }
            // The charts draw themselves in from the left, once, as the plan arrives.
            .mask(alignment: .leading) {
                GeometryReader { geo in
                    Rectangle().frame(width: arrived || reduceMotion ? geo.size.width : 0)
                }
            }
            .opacity(arrived ? 1 : 0)
            .animation(motion.draw.delay(reduceMotion ? 0 : Motion.stagger[1] + 0.1), value: arrived)
        }
    }

    private func dayColumn(_ day: Int, items: [OBFirstWeekItem]) -> some View {
        let chartHeight: CGFloat = items.count > 1 ? 20 : 44
        return VStack(spacing: BL.Space.s) {
            VStack(spacing: BL.Space.xs) {
                ForEach(items) { item in
                    ProfileView(steps: item.steps, height: chartHeight, onBlack: true, compact: true)
                }
            }
            .frame(height: 44, alignment: .bottom)
            // The sport under its chart, then the day, like labels under an axis. A rest day keeps the room.
            Image(systemName: (items.first?.sport ?? .run).symbol())
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(items.first?.sport.plateInk ?? .clear)
                .frame(height: glyphSize + 4)
                .opacity(items.isEmpty ? 0 : 1)
            Text(OBDays.short(day))
                .blWeekday()
                .foregroundStyle(items.isEmpty ? BL.onPlateSecondary : BL.onPlate)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(items.isEmpty
                            ? "\(OBDays.full(day)), rest"
                            : items.map { "\(OBDays.full(day)), \($0.name), \($0.minutes) minutes" }.joined(separator: ". "))
    }

    private var firstWeekNote: String {
        var note = model.firstWeekIsPartial
            ? "Your first week starts part way through, so it is short."
            : "A first look at a normal week of your plan."
        if firstWeek.contains(where: \.isTest) { note += " It includes a short test that sets your own paces." }
        let total = firstWeek.reduce(0) { $0 + $1.minutes }
        if total > 0 { note += " About \(OBFormat.duration(minutes: total).unbroken) this week." }
        return note
    }

    // MARK: Numbers under the plate

    /// The plan's size in one sentence, the two numbers in the heavier weight. When the week drawn above is
    /// clearly lighter than the average, the sentence says why the two differ.
    private var readouts: some View {
        let hours = "\(hoursText) \(hoursText == "1" ? "hour" : "hours")".unbroken
        let count = OBFormat.plural(sessions, "session", "sessions").unbroken
        let firstWeekMinutes = Double(firstWeek.reduce(0) { $0 + $1.minutes })
        let lighter = firstWeekMinutes > 0 && firstWeekMinutes < model.hoursPerWeek * 60 * 0.85
        return Text("\(Text(hours).font(BLFont.bodyEmphasis)) and \(Text(count).font(BLFont.bodyEmphasis)) a week, on average over the plan.\(lighter ? " Your first weeks are lighter and build up from there." : "")")
            .font(BLFont.body)
            .foregroundStyle(BL.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("\(hoursText) hours and \(sessions) sessions a week, on average over the plan.\(lighter ? " Your first weeks are lighter and build up from there." : "")")
    }

    // MARK: The season

    private var phaseSection: some View {
        OBSection(heading: "The shape of your plan") {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    phaseBand
                    bandKey
                }
                .groupRow()
                ForEach(phases) { phase in
                    RowDivider()
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                            JargonText(term: phase.term, label: phase.name, font: BLFont.bodyEmphasis)
                            Spacer(minLength: BL.Space.s)
                            Text(OBFormat.plural(phase.weeks, "week", "weeks"))
                                .font(BLFont.rowNumeral)
                                .foregroundStyle(BL.textPrimary)
                        }
                        Text(phase.blurb)
                            .font(BLFont.secondary)
                            .foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .groupRow()
                }
            }
            .group(padded: false)
        }
    }

    /// The whole plan in the chart's own language: one block per week, a gap between the parts, an easier week
    /// drawn shorter and a test week with a dot above it.
    private var phaseBand: some View {
        let list = model.phases
        let tests = model.testWeeks
        let easier = model.recoveryWeeks
        let ink = BL.textPrimary
        let radius = BL.Radius.block
        let full = segment
        let summary = phases.map { "\($0.name) \(OBFormat.plural($0.weeks, "week", "weeks"))" }.joined(separator: ", ")
        return Canvas { ctx, size in
            let total = list.reduce(0) { $0 + $1.1 }
            guard total > 0 else { return }
            let weekGap: CGFloat = 2, phaseGap: CGFloat = 6
            let gaps = weekGap * CGFloat(total - list.count) + phaseGap * CGFloat(max(0, list.count - 1))
            let width = max(1, (size.width - gaps) / CGFloat(total))
            var x: CGFloat = 0
            var week = 1
            for (_, length) in list {
                for _ in 0..<length {
                    let h = easier.contains(week) ? full * 0.6 : full
                    let rect = CGRect(x: x, y: size.height - h, width: width, height: h)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(radius, width / 2)), with: .color(ink))
                    if tests.contains(week) {
                        ctx.fill(Path(ellipseIn: CGRect(x: x + (width - 4) / 2, y: size.height - full - 7, width: 4, height: 4)), with: .color(ink))
                    }
                    x += width + weekGap
                    week += 1
                }
                x += phaseGap - weekGap
            }
        }
        .frame(height: segment + 7)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Plan phases, in order: \(summary)")
    }

    /// What the shorter block and the dot mean, each a glossary word.
    @ViewBuilder private var bandKey: some View {
        if !data.noRaceYet || !model.recoveryWeeks.isEmpty || !model.testWeeks.isEmpty {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                keyLine(mark: AnyView(RoundedRectangle(cornerRadius: BL.Radius.block, style: .continuous)
                            .fill(BL.textPrimary).frame(width: 8, height: segment * 0.6)),
                        term: .recoveryWeek, label: "Easier weeks",
                        text: "Every fourth week is lighter, so your body can catch up.")
                keyLine(mark: AnyView(Circle().fill(BL.textPrimary).frame(width: 4, height: 4)),
                        term: .testWeek, label: "Test weeks",
                        text: data.useEstimates
                            ? "Short tests in your first weeks replace the estimates with your own numbers."
                            : "Short tests every 6 weeks or so keep your numbers honest.")
            }
        }
    }

    private func keyLine(mark: AnyView, term: Term, label: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
            mark
                .frame(width: 12)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                JargonText(term: term, label: label, font: BLFont.caption.weight(.semibold))
                Text(text).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Why it looks like this

    /// Honest notes from the engine: why the plan differs from what was asked, and what it changed on the way.
    private var notes: [String] {
        var lines: [String] = []
        if data.effectiveHours != data.hoursPerWeek {
            lines.append("Your plan uses \(data.effectiveHours) hours a week to start gently, instead of \(data.hoursPerWeek).")
        }
        guard !data.noRaceYet else {
            lines.append(contentsOf: model.warnings.prefix(1))
            return lines
        }
        if let problem = model.problem { lines.insert(problem, at: 0) }
        let w = OBPlan.weeksUntil(data.raceDate)
        if model.problem == nil, w > weeks {
            lines.append("Your race is \(w) weeks away. The plan covers the last \(weeks) weeks. Until then, easy base weeks keep you moving.")
        }
        lines.append(contentsOf: model.warnings.prefix(2))
        return lines
    }

    /// The first sentence of a note, with its full stop.
    private static func firstSentence(_ text: String) -> String {
        guard let end = text.range(of: ". ") else { return text }
        return String(text[..<end.lowerBound]) + "."
    }

    private var deviceLine: String {
        var line = data.canSendToWatch
            ? "Each session can go to your watch, or you can follow it on your phone."
            : "You follow each session on your phone with voice cues."
        if data.hasHRVSource {
            line += " After 14 nights of sleep and heart data, a hard session can be eased when you are below your usual range. You can always keep the planned one."
        }
        if data.hasRecoverySource, !data.hasHRVSource {
            line += " Sleep and resting heart rate are shown as notes. Your plan does not change from them."
        }
        return line
    }

    private var reasoning: some View {
        let lines = notes
        return VStack(alignment: .leading, spacing: BL.Space.m) {
            if let first = lines.first {
                Text(Self.firstSentence(first))
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            DisclosureGroup(isExpanded: $showWhy) {
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    ForEach(lines, id: \.self) { line in
                        Text(line)
                            .font(BLFont.body)
                            .foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(data.orderedDevices.map(\.title).joined(separator: ", "))
                            .font(BLFont.bodyEmphasis)
                            .foregroundStyle(BL.textPrimary)
                        Text(deviceLine)
                            .font(BLFont.body)
                            .foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, BL.Space.s)
            } label: {
                Text("Why it looks like this")
                    .font(BLFont.bodyEmphasis)
                    .foregroundStyle(BL.textPrimary)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .tint(BL.textPrimary)
        }
    }

    // MARK: Effort numbers

    private var numbersRow: some View {
        RowGroup(padded: false) {
            Button { showNumbers = true } label: {
                ValueRow(title: "Effort numbers", value: data.useEstimates ? "Estimated" : "Your numbers")
                    .groupRow()
            }
            .buttonStyle(CardPressStyle(radius: 0))
            .accessibilityHint("Shows the paces and power your sessions are set from")
        }
        .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
    }
}

private extension View {
    /// One beat of the plan arriving: a short rise and a fade, each beat a little after the last.
    /// Under Reduce Motion everything fades in together.
    func arriving(_ arrived: Bool, beat: Int, motion: Motion) -> some View {
        self
            .opacity(arrived ? 1 : 0)
            .offset(y: arrived || motion.reduce ? 0 : Motion.rise)
            .animation(motion.moment.delay(motion.reduce ? 0 : Motion.stagger[min(beat, Motion.stagger.count - 1)]), value: arrived)
    }
}
