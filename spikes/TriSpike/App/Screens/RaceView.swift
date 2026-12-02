import SwiftUI

/// The race, staged by how close it is. Far out: the countdown and the race-day chart on the plate, the legs as a
/// table, and the things to get ready behind rows. Race week: the same things open on the page. Race morning: the
/// time left to the start, then what is next. After the start time: a calm page with the targets.
struct RaceView: View {
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 96
    @ScaledMetric(relativeTo: .body) private var profileHeight: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var guideDisc: CGFloat = 36
    @ScaledMetric(relativeTo: .body) private var guideGlyph: CGFloat = 17
    @Environment(\.dynamicTypeSize) private var type

    /// Checklist ticks survive relaunch. One record per ticked item, keyed by list title and item text
    /// (not index) so editing or reordering a list never moves a tick onto a different item.
    @AppStorage("race.checked") private var checkedRaw = ""
    @State private var addRaceDate = false
    /// Width inside the plate, for the size of the time remaining.
    @State private var plateWidth: CGFloat = 300
    /// Only people who chose Apple Watch can send the race to a watch.
    @ObservedObject private var setup = UserSetup.shared

    // Transition estimates in seconds. The three legs plus these make the predicted finish.
    private static let t1: TimeInterval = 120
    private static let t2: TimeInterval = 60

    /// Race morning mode starts on race day. `-raceMorning` previews it for screenshots and testing: when the real
    /// clock is already past the start time, the preview shows 1 h 35 min to go. `-raceStarted` previews the page
    /// after the start time.
    private static let previewRaceMorning = LaunchArgs.hasFlag("-raceMorning")
    private static let previewRaceStarted = LaunchArgs.hasFlag("-raceStarted")
    private var isRaceMorning: Bool { (Demo.hasRace && Demo.daysToRace <= 0) || Self.previewRaceMorning || Self.previewRaceStarted }
    /// From race week on, the timeline, the lists and fueling are open on the page.
    private var isRaceWeek: Bool { Demo.daysToRace <= 7 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                    if isRaceMorning {
                        raceDay
                    } else if !Demo.hasRace {
                        noRace
                        legsSection
                        guideLink
                        section("Fueling") { FuelingGroup() }
                        shareSection
                    } else {
                        countdownPlate
                        legsSection
                        guideLink
                        if isRaceWeek { gettingReadyInline } else { gettingReadyRows }
                        shareSection
                    }
                }
                .padding(.horizontal, BL.Space.gutter)
                .padding(.top, BL.Space.s)
                .padding(.bottom, BL.Space.xl)
            }
            .shotScroll()
            .background(BL.background.ignoresSafeArea())
            .bottomEdgeSolid()
            .navigationTitle("Race")
            .toolbarTitleDisplayMode(.large)
            .fullScreenCover(isPresented: $addRaceDate) { EditSetupCover() }
        }
    }

    /// A heading with its content 8 pt under it.
    private func section<Content: View>(_ title: String, trailing: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            SectionHeading(title, trailing: trailing)
            content()
        }
    }

    // MARK: Numbers computed from the plan

    private var predicted: TimeInterval {
        Demo.raceLegs.reduce(0) { $0 + $1.seconds } + Self.t1 + Self.t2
    }

    private var raceDate: Date {
        Demo.calendar.date(byAdding: .day, value: Demo.daysToRace, to: Demo.today) ?? Demo.today
    }

    private var raceDateText: String {
        raceDate.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    private var daysWord: String { Demo.daysToRace == 1 ? "day" : "days" }

    /// The legs with T1 and T2 between them as narrow hollow notches (recovery steps in the next leg's sport).
    private var profileSteps: [PlanStep] {
        let legs = Demo.raceLegs
        guard legs.count == 3 else { return legs }
        return [
            legs[0],
            PlanStep(sport: legs[1].sport, kind: .recovery, name: "Swim to bike transition", seconds: Self.t1, level: 1, target: nil),
            legs[1],
            PlanStep(sport: legs[2].sport, kind: .recovery, name: "Bike to run transition", seconds: Self.t2, level: 1, target: nil),
            legs[2],
        ]
    }

    private var raceChart: some View {
        ProfileView(steps: profileSteps, mode: .structure, height: profileHeight, ruler: true, onBlack: true)
    }

    // MARK: Countdown

    /// The race on the plate: its name, the days to go, when it starts, the day drawn as a chart, and the finish.
    private var countdownPlate: some View {
        Plate {
            VStack(alignment: .leading, spacing: BL.Space.l) {
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text(Demo.raceName).font(BLFont.heading).foregroundStyle(BL.onPlate)
                        .fixedSize(horizontal: false, vertical: true)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) { count; toGo }
                        VStack(alignment: .leading, spacing: 0) { count; toGo }
                    }
                    Text(raceDateText).font(BLFont.secondary).foregroundStyle(BL.onPlateSecondary)
                    Text("Race starts \(Demo.raceStartLabel). Wake up at \(Demo.raceWakeLabel).")
                        .font(BLFont.secondary).foregroundStyle(BL.onPlateSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(Demo.raceName). \(Demo.daysToRace) \(daysWord) to go. \(raceDateText). Race starts \(Demo.raceStartLabel). Wake up at \(Demo.raceWakeLabel).")
                VStack(alignment: .leading, spacing: BL.Space.s) {
                    raceChart
                    finishLine
                }
            }
        }
    }

    private var count: some View {
        Text("\(Demo.daysToRace)")
            .font(BLFont.display(min(120, max(72, countSize))))
            .tracking(BLFont.displayTracking)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(BL.onPlate)
    }

    private var toGo: some View {
        Text("\(daysWord) to go").font(BLFont.heading).foregroundStyle(BL.onPlateSecondary).lineLimit(1)
    }

    /// "Finish about 3 h 32 min": the words quiet, the time in the numeral voice.
    private var finishLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
            Text("Finish about").font(BLFont.label).foregroundStyle(BL.onPlateSecondary)
            Text(duration(predicted).unbroken).font(BLFont.numeralM).foregroundStyle(BL.onPlate)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Finish about \(duration(predicted))")
    }

    // MARK: Race day legs

    private var legsSection: some View {
        section("Race day") {
            legsGroup
            VStack(alignment: .leading, spacing: BL.Space.s) {
                Text(Demo.raceModel.caveat)
                    .fixedSize(horizontal: false, vertical: true)
                if !Demo.raceModel.typicalLegs.isEmpty {
                    Text("Times for \(typicalWords) are typical for your level, not a prediction. A test turns them into your own.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .font(BLFont.caption)
            .foregroundStyle(BL.textSecondary)
            .padding(.top, BL.Space.xs)
        }
    }

    /// Swim, bike and run with their times and targets, and the two changes between them as slim rows.
    private var legsGroup: some View {
        let legs = Demo.raceLegs
        return RowGroup {
            ForEach(Array(legs.enumerated()), id: \.offset) { i, leg in
                legRow(leg)
                if i < legs.count - 1 {
                    HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                        JargonText(term: .transition, label: i == 0 ? "Transition to bike" : "Transition to run",
                                   font: BLFont.secondary, ink: BL.textSecondary)
                        Spacer(minLength: BL.Space.s)
                        Text("about \(duration(i == 0 ? Self.t1 : Self.t2))")
                            .font(BLFont.secondary.monospacedDigit())
                            .foregroundStyle(BL.textSecondary)
                    }
                    .accessibilityElement(children: .contain)
                }
            }
        }
    }

    private func legRow(_ leg: PlanStep) -> some View {
        HStack(alignment: .center, spacing: BL.Space.m) {
            SportDisc(sport: leg.sport, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(leg.name).font(BLFont.headline).foregroundStyle(BL.textPrimary)
                if let t = leg.target {
                    // Numerals are never sport-coloured: the sport is the disc.
                    TargetText(raw: t, ink: BL.textPrimary).multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: BL.Space.s)
            Text(duration(leg.seconds)).font(BLFont.rowNumeral).foregroundStyle(BL.textPrimary)
                .lineLimit(1).fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(legLabel(leg))
    }

    private var typicalWords: String {
        let names = [Sport.swim, .bike, .run].filter { Demo.raceModel.typicalLegs.contains($0) }.map { $0.word.lowercased() }
        switch names.count {
        case 0: return ""
        case 1: return "the " + names[0]
        case 2: return "the " + names.joined(separator: " and ")
        default: return "the swim, bike and run"
        }
    }

    private func legLabel(_ leg: PlanStep) -> String {
        var parts = [leg.sport.word, leg.name, duration(leg.seconds)]
        if let t = leg.target { parts.append("target " + t) }
        return parts.joined(separator: ", ")
    }

    // MARK: Guide and share

    /// The plain race day explainer and the beginner gear list.
    private var guideLink: some View {
        RowGroup(padded: false) {
            NavigationLink {
                RaceGuideView(race: setup.data.raceChoice)
            } label: {
                HStack(spacing: BL.Space.m) {
                    Image(systemName: "text.book.closed")
                        .font(.system(size: guideGlyph, weight: .semibold))
                        .foregroundStyle(BL.textPrimary)
                        .frame(width: guideDisc, height: guideDisc)
                        .background(BL.controlFill, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("What to expect on race day").font(BLFont.headline).foregroundStyle(BL.textPrimary)
                        Text("The start, the changing areas, what to eat and wear, and what to bring.")
                            .font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: BL.Space.s)
                    RowChevron()
                }
                .groupRow()
            }
            .buttonStyle(CardPressStyle(radius: 0))
        }
        .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
    }

    /// A clean picture of the race to share. Made on the phone.
    private var shareSection: some View {
        section("Share") {
            ShareCardButton(data: ShareCards.race(
                name: Demo.raceName, race: setup.data.raceChoice, hasRace: Demo.hasRace, daysToRace: Demo.daysToRace,
                raceDate: raceDate, estimatedFinish: predicted, weekLabel: Demo.weekLabel), title: "Share race card")
        }
    }

    // MARK: No race yet

    private var noRace: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                Text("No race date yet").font(BLFont.title).foregroundStyle(BL.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text("Your plan is \(Demo.totalWeeks) weeks of mostly easy training, and a new block starts when it ends. When you sign up for a race, add the date here. Your completed sessions are kept. Below is what race day looks like for the distance you picked.")
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button { addRaceDate = true } label: { Label("Add a race date", systemImage: "calendar.badge.plus") }
                .buttonStyle(PrimaryButtonStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Getting ready

    private var checkedKeys: Set<String> { RaceChecks.keys(checkedRaw) }

    private func ticked(_ list: Demo.Checklist) -> String {
        let keys = checkedKeys
        let done = list.items.filter { keys.contains(RaceChecks.key(list, $0)) }.count
        return "\(done) of \(list.items.count)"
    }

    /// More than a week out: each thing to get ready is one row that opens its own page.
    private var gettingReadyRows: some View {
        section("Getting ready") {
            RowGroup(padded: false) {
                NavigationLink {
                    RacePage(title: "Timeline") { TimelineGroup(items: Demo.timeline) }
                } label: { ValueRow(title: "Timeline").groupRow() }
                    .buttonStyle(CardPressStyle(radius: 0))
                ForEach(Demo.checklists) { list in
                    NavigationLink {
                        RacePage(title: list.title) { ChecklistGroup(list: list) }
                    } label: { ValueRow(title: list.title, value: ticked(list)).groupRow() }
                        .buttonStyle(CardPressStyle(radius: 0))
                        .accessibilityLabel("\(list.title), \(ticked(list)) ticked")
                }
                NavigationLink {
                    RacePage(title: "Fueling") { FuelingGroup() }
                } label: { ValueRow(title: "Fueling").groupRow() }
                    .buttonStyle(CardPressStyle(radius: 0))
            }
            .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
        }
    }

    /// Race week: the same things, open on the page.
    @ViewBuilder private var gettingReadyInline: some View {
        section("Timeline") { TimelineGroup(items: Demo.timeline) }
        ForEach(Demo.checklists) { list in checklistSection(list) }
        section("Fueling") { FuelingGroup() }
    }

    private func checklistSection(_ list: Demo.Checklist) -> some View {
        section(list.title, trailing: ticked(list)) { ChecklistGroup(list: list) }
    }

    // MARK: Race day

    /// Race day follows the clock: before the start it counts down, after it there is nothing left to prepare.
    private var raceDay: some View {
        TimelineView(.everyMinute) { context in
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                if let minutes = minutesLeft(at: context.date) {
                    morning(minutes: minutes)
                } else {
                    afterStart
                }
            }
        }
    }

    /// Minutes to the start as the page shows them. The previews stand in for a clock that is not on race morning.
    private func minutesLeft(at now: Date) -> Int? {
        if Self.previewRaceStarted { return nil }
        if let real = minutesUntilStart(from: now) { return real }
        return Self.previewRaceMorning ? 95 : nil
    }

    /// Whole minutes until the start gun today, or nil once it has passed or the start time cannot be read.
    private func minutesUntilStart(from now: Date) -> Int? {
        let parts = Demo.raceStart.split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2,
              let start = Demo.calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: now) else { return nil }
        let minutes = Int((start.timeIntervalSince(now) / 60).rounded(.up))
        return minutes > 0 ? minutes : nil
    }

    @ViewBuilder private func morning(minutes: Int) -> some View {
        let today = Demo.timeline.filter { $0.daysBefore == nil }
        let items = today.isEmpty ? Demo.timeline : today
        morningPlate(minutes: minutes)
        // The timeline carries its times inside its sentences, so they cannot be compared with the clock:
        // the first thing on it is what is next.
        if let next = items.first {
            section("Next") {
                RowGroup {
                    HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                        Image(systemName: next.symbol)
                            .font(.system(size: glyphSize, weight: .semibold))
                            .foregroundStyle(BL.textPrimary)
                            .frame(width: glyphWidth)
                            .accessibilityHidden(true)
                        // Reading text in the reading weight; only the clock times stand out.
                        Text(Self.timesEmphasised(next.text)).font(BLFont.body).foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        if items.count > 1 {
            section("Timeline") { TimelineGroup(items: Array(items.dropFirst())) }
        }
        if let list = Demo.checklists.first(where: { $0.title == "Race morning" }) {
            checklistSection(list)
        }
        morningSentence
        morningAction
        shareSection
    }

    /// The clock times in a sentence ("4:00 am") in the semibold weight, the rest as it is.
    static func timesEmphasised(_ text: String) -> AttributedString {
        var out = AttributedString(text)
        guard let pattern = try? Regex("[0-9]{1,2}:[0-9]{2}(\u{00A0}| )?(am|pm|AM|PM)?") else { return out }
        for match in text.matches(of: pattern) {
            guard let range = Range(match.range, in: out) else { continue }
            out[range].font = BLFont.bodyEmphasis
        }
        return out
    }

    /// How long until the start, as large as the plate allows, and the one line of logistics. The start time is
    /// said once; the size comes from the width and the length of the time, so "11 h 35 min" fits like "1 h 35 min".
    private func morningPlate(minutes: Int) -> some View {
        let left = duration(TimeInterval(minutes * 60))
        // The compressed heavy face is about 0.42 of its size wide per character.
        let fitted = plateWidth / (CGFloat(max(4, left.count)) * 0.42)
        return Plate {
            VStack(alignment: .leading, spacing: BL.Space.xs) {
                Text(left.unbroken)
                    .font(BLFont.clock(min(120, max(44, fitted))))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .foregroundStyle(BL.onPlate)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { plateWidth = $0 }
                Text("until your \(Demo.raceStartLabel.unbroken) start").font(BLFont.heading).foregroundStyle(BL.onPlateSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Wake up at \(Demo.raceWakeLabel.unbroken).")
                    .font(BLFont.secondary).foregroundStyle(BL.onPlateSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, BL.Space.s)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(left) until your \(Demo.raceStartLabel) start. Wake up at \(Demo.raceWakeLabel).")
            .accessibilityAddTraits(.updatesFrequently)
        }
    }

    /// The start time has gone by: nothing to tick, nothing to time. The day and the targets, and that is all.
    @ViewBuilder private var afterStart: some View {
        Plate {
            VStack(alignment: .leading, spacing: BL.Space.l) {
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text("Race day").font(BLFont.title).foregroundStyle(BL.onPlate)
                        .accessibilityAddTraits(.isHeader)
                    Text("Your \(Demo.raceStartLabel) start time has passed.").font(BLFont.body).foregroundStyle(BL.onPlate)
                        .fixedSize(horizontal: false, vertical: true)
                }
                raceChart
            }
        }
        VStack(alignment: .leading, spacing: BL.Space.m) {
            morningSentence
            legsGroup
        }
        shareSection
    }

    private var morningSentence: some View {
        Text("Your targets are ranges. Start easy and let the effort build.")
            .font(BLFont.body)
            .foregroundStyle(BL.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var morningAction: some View {
        if setup.canSendToWatch {
            // Start time first, so the watch shows the race at the hour it begins.
            WatchSendControl(key: "race", title: "Send race to watch", scheduledFor: Demo.raceDate,
                             preferredMinutes: Demo.raceModel.startMinutes) {
                [EngineAdapter.shared.raceDayPlan()]
            }
        } else {
            raceTrackingNote
        }
    }

    /// No watch to send to: say plainly how race day works with the way the athlete records.
    private var raceTrackingNote: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
            Image(systemName: setup.followDevice.symbol)
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(BL.textPrimary)
                .frame(width: glyphWidth)
                .accessibilityHidden(true)
            Text(raceTrackingCopy).font(BLFont.body).foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .group()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Recording the race. \(raceTrackingCopy)")
    }

    private var raceTrackingCopy: String {
        switch setup.followDevice {
        case .whoop, .oura: "Your band records your heart rate. You will not carry your phone in the race, so learn your targets before the start."
        case .garmin, .otherWatch: "Your watch records the race. You will not carry your phone in the race, so learn your targets before the start."
        default: "You will not carry your phone in the race, so learn your targets before the start."
        }
    }
}

// MARK: Pieces shared by the page and the pushed pages

/// Where the checklist ticks are kept: one line per ticked item in "race.checked".
private enum RaceChecks {
    static func keys(_ raw: String) -> Set<String> { Set(raw.split(separator: "\n").map(String.init)) }
    static func key(_ list: Demo.Checklist, _ item: String) -> String { list.title + "\u{1F}" + item }
}

/// One of the things to get ready, on its own page.
private struct RacePage<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            content
                .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, BL.Space.gutter)
                .padding(.top, BL.Space.s)
                .padding(.bottom, BL.Space.xl)
        }
        .background(BL.background.ignoresSafeArea())
        .navigationTitle(title)
        .toolbarTitleDisplayMode(.inline)
    }
}

/// The plan for the days before the race and the day itself, one row each.
private struct TimelineGroup: View {
    var items: [Demo.TimelineItem]
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28

    var body: some View {
        RowGroup(dividerInset: BL.Space.rowH + glyphWidth + BL.Space.m) {
            ForEach(items) { item in
                HStack(alignment: .top, spacing: BL.Space.m) {
                    Image(systemName: item.done ? "checkmark.circle.fill" : item.symbol)
                        .font(.system(size: glyphSize, weight: .semibold))
                        .foregroundStyle(item.done ? BL.success : BL.textPrimary)
                        .frame(width: glyphWidth)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.when).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                        Text(item.text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.when), \(item.text)\(item.done ? ", done" : "")")
            }
        }
    }
}

/// One checklist. Reads and writes the same record as the count on the Race page.
private struct ChecklistGroup: View {
    var list: Demo.Checklist
    @AppStorage("race.checked") private var checkedRaw = ""
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 22

    var body: some View {
        // The check mark is drawn a fifth wider than its point size.
        RowGroup(dividerInset: BL.Space.rowH + markSize * 1.2 + BL.Space.m, padded: false) {
            ForEach(Array(list.items.enumerated()), id: \.offset) { _, item in
                ChecklistRow(text: item, done: Binding(
                    get: { RaceChecks.keys(checkedRaw).contains(RaceChecks.key(list, item)) },
                    set: { on in
                        var keys = RaceChecks.keys(checkedRaw)
                        let k = RaceChecks.key(list, item)
                        if on { keys.insert(k) } else { keys.remove(k) }
                        checkedRaw = keys.sorted().joined(separator: "\n")
                    }))
                    .padding(.horizontal, BL.Space.rowH)
            }
        }
    }
}

/// What to eat and drink on each leg, and the line about your stomach under it.
private struct FuelingGroup: View {
    @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            RowGroup(dividerInset: BL.Space.rowH + min(disc, 28 * 1.6) + BL.Space.m) {
                ForEach(Demo.raceModel.fueling) { row in
                    HStack(alignment: .top, spacing: BL.Space.m) {
                        SportDisc(sport: row.sport, size: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(row.sport.word), \(duration(row.seconds))").font(BLFont.headline).foregroundStyle(BL.textPrimary)
                            Text(row.text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Text(Demo.raceModel.stomachLine)
                .font(BLFont.caption).foregroundStyle(BL.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, BL.Space.xs)
        }
    }
}
