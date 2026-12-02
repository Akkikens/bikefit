import SwiftUI

/// The week: how far along it is in one sentence, where it sits in the season on the plate, then each day as a
/// ruled row. Earlier and later weeks are one tap in the navigation bar or one sideways drag away.
struct WeekView: View {
    @Binding var playerSession: Session?
    @ScaledMetric(relativeTo: .body) private var dateColumn: CGFloat = 34
    @ScaledMetric(relativeTo: .body) private var todayDisc: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var chartWidth: CGFloat = 64
    @State private var path: [Session] = []
    @ObservedObject private var engine = EngineAdapter.shared
    /// Weeks from the current one. 0 is this week.
    @State private var offset = 0
    /// Which way the last page change went, set before the change so the old week leaves the right way.
    @State private var forward = true
    /// How far the finger has pulled the week sideways.
    @State private var dragX: CGFloat = 0
    /// Nil until a drag has moved far enough to say whether it is sideways (true) or a scroll (false).
    @State private var dragIsSideways: Bool?
    @GestureState private var fingerDown = false
    /// True from the moment a drag turns sideways until just after it ends, so letting go over a row does not open it.
    @State private var swallowTap = false
    @State private var confirmEase = false
    @State private var changed = 0
    @State private var markedDone = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type

    private var motion: Motion { Motion(reduce: reduceMotion) }

    /// The week on screen. Falls back to this week when the plan changed and the week browsed to is gone.
    private var page: WeekPage? { engine.weekPage(offset: offset) ?? engine.weekPage(offset: 0) }
    private var shownOffset: Int { page?.offset ?? 0 }
    private var days: [PlanDay] { page?.days ?? Demo.week }
    private static let weekday: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE d"; return f }()
    private static let weekdayShort: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE"; return f }()
    private static let dayNumber: DateFormatter = { let f = DateFormatter(); f.dateFormat = "d"; return f }()
    private static let spokenDay: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE d"; return f }()

    // The totals come from the plan, so they always agree with the rows under them.
    private var allSessions: [Session] { days.flatMap(\.sessions) }
    private var countedSessions: [Session] { allSessions.filter { $0.state != .skipped } }
    private var plannedMinutes: Int { countedSessions.reduce(0) { $0 + $1.minutes } }
    private var doneSessions: [Session] { allSessions.filter { $0.state == .done } }
    private var doneMinutes: Int { doneSessions.reduce(0) { $0 + ($1.doneMinutes ?? $1.minutes) } }
    /// Sum of the engine's Load for the sessions done, so this screen and Session detail agree.
    private var loadSoFar: Int { doneSessions.reduce(0) { $0 + $1.loadPoints } }
    private var loadIsEstimated: Bool { doneSessions.contains { $0.loadEstimated } }
    /// "40 min", "2 h 10 min", and "0 min" rather than "0 s" when nothing is done yet.
    private func time(_ minutes: Int) -> String { minutes == 0 ? "0 min" : duration(TimeInterval(minutes * 60)) }

    /// Easing is offered for the week you are in, while something in it is still to do.
    private var canEase: Bool {
        shownOffset == 0 && !engine.model.weekEased && allSessions.contains { $0.state == .planned }
    }
    private var canUndoEase: Bool { engine.model.weekEased }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                weekBody
                    // The week follows the finger; the offset lives inside the page's identity, so a week that is
                    // leaving keeps going the way it was pulled.
                    .offset(x: dragX)
                    .id(shownOffset)
                    .transition(motion.pageTransition(forward: forward))
                    .padding(.horizontal, BL.Space.gutter)
                    .padding(.top, BL.Space.s)
                    .padding(.bottom, BL.Space.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .simultaneousGesture(weekDrag)
            }
            .shotScroll()
            .background(BL.background.ignoresSafeArea())
            .bottomEdgeSolid()
            .navigationTitle(shownOffset == 0 ? Demo.weekLabel : (page?.title ?? Demo.weekLabel))
            .toolbarTitleDisplayMode(.large)
            .toolbar { toolbar }
            .confirmationDialog("Make the rest of this week easier?", isPresented: $confirmEase, titleVisibility: .visible) {
                Button("Make it easier") {
                    withAnimation(motion.layout) { engine.easeCurrentWeek() }
                    changed += 1
                }
                Button("Keep the plan", role: .cancel) {}
            } message: {
                Text(EaseWeek.confirmMessage)
            }
            .sensoryFeedback(.selection, trigger: shownOffset)
            .sensoryFeedback(.selection, trigger: changed)
            .sensoryFeedback(.success, trigger: markedDone)
            // A drag the scroll view took over never ends, so the week is put back when the finger lets go.
            .onChange(of: fingerDown) { _, down in
                guard !down else { return }
                Task { @MainActor in
                    dragIsSideways = nil
                    if dragX != 0 { withAnimation(motion.release()) { dragX = 0 } }
                    try? await Task.sleep(for: .milliseconds(200))
                    if !fingerDown { swallowTap = false }
                }
            }
            .navigationDestination(for: Session.self) { SessionDetailView(session: $0, playerSession: $playerSession) }
        }
    }

    // MARK: Navigation bar

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        if shownOffset != 0 {
            ToolbarItem(placement: .topBarLeading) {
                Button("This week") { set(0) }
            }
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { move(-1) } label: { Image(systemName: "chevron.left") }
                .disabled(!(page?.canGoBack ?? false))
                .accessibilityLabel("Earlier week")
            Button { move(1) } label: { Image(systemName: "chevron.right") }
                .disabled(!(page?.canGoForward ?? false))
                .accessibilityLabel("Later week")
            // Always in the bar, so the arrows never move while paging; dimmed when it has nothing to offer.
            Menu {
                if canEase {
                    Button("This week feels too hard", systemImage: "leaf") { confirmEase = true }
                }
                if canUndoEase {
                    Button("Undo, go back to the plan", systemImage: "arrow.uturn.backward") {
                        withAnimation(motion.layout) { engine.undoEaseCurrentWeek() }
                        changed += 1
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle").accessibilityLabel("More")
            }
            .disabled(!canEase && !canUndoEase)
        }
    }

    // MARK: Browsing

    private func move(_ delta: Int) { set(shownOffset + delta) }

    private func set(_ new: Int, animation: Animation? = nil) {
        guard new != shownOffset, engine.weekPage(offset: new) != nil else { return }
        // Direction first, so the week on screen leaves toward the side the new one does not come from.
        forward = new > shownOffset
        withAnimation(animation ?? motion.page) {
            offset = new
            dragX = 0
        }
        AccessibilityNotification.Announcement("\(WeekBrowse.relativeLabel(offset: new)), \(engine.weekPage(offset: new)?.range ?? "")").post()
    }

    /// A sideways drag pages the week. The week follows the finger one to one, resists when there is no week that
    /// way, and changes when pulled far enough or flicked. A drag that is mostly up or down is left to the scroll.
    private var weekDrag: some Gesture {
        DragGesture(minimumDistance: 20)
            .updating($fingerDown) { _, down, _ in down = true }
            .onChanged { value in
                let dx = value.translation.width, dy = value.translation.height
                if dragIsSideways == nil { dragIsSideways = abs(dx) > 1.5 * abs(dy) }
                guard dragIsSideways == true else { return }
                swallowTap = true
                dragX = canPage(dx > 0 ? -1 : 1) ? dx : dx * 0.2
            }
            .onEnded { value in
                let sideways = dragIsSideways == true
                dragIsSideways = nil
                guard sideways else { return }
                let dx = value.translation.width
                let delta = dx > 0 ? -1 : 1
                let thrown = abs(value.predictedEndTranslation.width) > 160 && value.predictedEndTranslation.width * dx > 0
                if canPage(delta), abs(dx) > 80 || thrown {
                    let speed = min(8, abs(value.velocity.width) / 300)
                    set(shownOffset + delta, animation: motion.release(velocity: speed))
                } else {
                    // Back where it was, at the speed the finger left it.
                    let relative = dragX == 0 ? 0 : max(-12, min(12, value.velocity.width / -dragX))
                    withAnimation(motion.release(velocity: relative)) { dragX = 0 }
                }
            }
    }

    private func canPage(_ delta: Int) -> Bool {
        delta < 0 ? (page?.canGoBack ?? false) : (page?.canGoForward ?? false)
    }

    // MARK: The week

    private var weekBody: some View {
        VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
            header
            if shownOffset != 0 {
                if let note = page?.note { canvasNote(note) }
            } else if let begins = Demo.model.planBeginsOn {
                canvasNote("Your race plan starts on \(begins.formatted(.dateTime.day().month(.wide))). Until then, easy base weeks keep you moving.")
            } else {
                seasonPlate
            }
            dayRows
        }
    }

    /// When this week is, and how far along it is: one line of dates, one sentence of progress, one line of load.
    private var header: some View {
        VStack(alignment: .leading, spacing: BL.Space.xs) {
            Text(whenLine)
                .font(BLFont.secondary)
                .foregroundStyle(BL.textSecondary)
            Text("\(doneSessions.count) of \(countedSessions.count) sessions, \(time(doneMinutes).unbroken) of \(time(plannedMinutes).unbroken)")
                .font(BLFont.body.monospacedDigit())
                .foregroundStyle(BL.textPrimary)
                .contentTransition(.numericText())
                .animation(motion.quick, value: doneMinutes)
                .animation(motion.quick, value: plannedMinutes)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) { loadLine }
                VStack(alignment: .leading, spacing: BL.Space.xs) { loadLine }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var whenLine: String {
        let relative = WeekBrowse.relativeLabel(offset: shownOffset)
        guard let range = page?.range, !range.isEmpty else { return relative }
        return "\(relative), \(range)"
    }

    @ViewBuilder private var loadLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.xs) {
            JargonText(term: .load, label: "Training load", font: BLFont.secondary, ink: BL.textSecondary)
            Text("\(loadSoFar) points")
                .font(BLFont.secondary.monospacedDigit())
                .foregroundStyle(BL.textSecondary)
                .contentTransition(.numericText())
                .animation(motion.quick, value: loadSoFar)
        }
        if loadIsEstimated {
            JargonText(term: .estimated, label: "estimate", font: BLFont.secondary, ink: BL.textSecondary)
        }
    }

    private func canvasNote(_ text: String) -> some View {
        Text(text)
            .font(BLFont.body)
            .foregroundStyle(BL.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Where this week sits in the season: the phase, the days to the race, and the plan one segment per week.
    private var seasonPlate: some View {
        let position = SeasonPosition.current
        return Plate {
            VStack(alignment: .leading, spacing: BL.Space.l) {
                if type.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: BL.Space.m) { phaseWords(position.phase); daysToRace(.leading) }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                        phaseWords(position.phase)
                        Spacer(minLength: 0)
                        daysToRace(.trailing)
                    }
                }
                SeasonBand()
                if let note = SeasonPosition.note {
                    JargonText(term: note.term, label: note.label, font: BLFont.caption, ink: BL.onPlate)
                }
                // What the short block and the dot mean, when the plan has them.
                if !Demo.recoveryWeeks.isEmpty || !Demo.testWeeks.isEmpty {
                    SeasonBandNotes(showsTest: !Demo.testWeeks.isEmpty, showsRecovery: !Demo.recoveryWeeks.isEmpty)
                }
            }
        }
    }

    private func phaseWords(_ phase: Phase) -> some View {
        VStack(alignment: .leading, spacing: BL.Space.xs) {
            JargonText(term: phase.glossaryTerm, font: BLFont.headline, ink: BL.onPlate)
            Text(SeasonPosition.subtitle).font(BLFont.secondary).foregroundStyle(BL.onPlateSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func daysToRace(_ alignment: HorizontalAlignment) -> some View {
        if Demo.hasRace {
            VStack(alignment: alignment, spacing: BL.Space.xs) {
                Text("\(Demo.daysToRace)").font(BLFont.numeralM).foregroundStyle(BL.onPlate)
                Text(Demo.daysToRace == 1 ? "day to race" : "days to race")
                    .font(BLFont.unit).foregroundStyle(BL.onPlateSecondary)
                    .lineLimit(1).fixedSize()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(Demo.daysToRace) \(Demo.daysToRace == 1 ? "day" : "days") to race")
        }
    }

    // MARK: Days

    /// One line of the week: a session with its day, or a run of rest days said once.
    private enum DayItem: Identifiable {
        case session(PlanDay, Session, showsDate: Bool)
        case rest([PlanDay])

        var id: String {
            switch self {
            case .session(_, let s, _): "s-\(s.id.uuidString)"
            case .rest(let days): "r-\(days.first?.id.uuidString ?? "")"
            }
        }
    }

    /// Sessions in order, with each run of rest days folded into one line. Today always gets its own line.
    private var items: [DayItem] {
        var out: [DayItem] = []
        var resting: [PlanDay] = []
        func flush() { if !resting.isEmpty { out.append(.rest(resting)); resting = [] } }
        for day in days {
            if day.sessions.isEmpty {
                if day.isToday { flush(); out.append(.rest([day])) } else { resting.append(day) }
            } else {
                flush()
                for (i, s) in day.sessions.enumerated() { out.append(.session(day, s, showsDate: i == 0)) }
            }
        }
        flush()
        return out
    }

    private var dayRows: some View {
        RowGroup(padded: false) {
            ForEach(items) { item in
                switch item {
                case .session(let day, let s, let showsDate):
                    // A button, not a link, so a sideways drag that ends over the row pages the week and nothing else.
                    Button { if !swallowTap { path.append(s) } } label: { sessionRow(day, s, showsDate: showsDate) }
                        .buttonStyle(CardPressStyle(radius: 0))
                        .contextMenu { rowMenu(s) }
                case .rest(let days):
                    restRow(days)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
    }

    private func sessionRow(_ day: PlanDay, _ s: Session, showsDate: Bool) -> some View {
        HStack(alignment: .center, spacing: BL.Space.m) {
            // At the largest text sizes the day and the sport sit above the name, so the name has the full width.
            if !type.isAccessibilitySize {
                dateMark(day).opacity(showsDate ? 1 : 0)
                SportDisc(sport: s.sport, second: s.brickSecond, size: 28)
            }
            VStack(alignment: .leading, spacing: BL.Space.xs) {
                if type.isAccessibilitySize {
                    HStack(spacing: BL.Space.s) {
                        SportDisc(sport: s.sport, second: s.brickSecond, size: 28)
                        Text(Self.weekday.string(from: day.date) + (day.isToday ? ", today" : ""))
                            .font(BLFont.secondary.monospacedDigit())
                            .foregroundStyle(day.isToday ? BL.textPrimary : BL.textSecondary)
                    }
                }
                Text(s.name).font(BLFont.headline).foregroundStyle(BL.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                // The small chart says the state by its fill; the words beside it say how long.
                HStack(alignment: .center, spacing: BL.Space.s) {
                    if !type.isAccessibilitySize {
                        ProfileView(steps: s.steps, mode: .state(s.state), height: chartHeight, compact: true)
                            .frame(width: chartWidth)
                    }
                    Text(detailLine(s)).font(BLFont.secondary.monospacedDigit()).foregroundStyle(BL.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            StateMark(state: s.state)
        }
        .groupRow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(day, s))
        .accessibilityHint("Opens the session")
    }

    /// The weekday over the day of the month. Today's number sits in the accent circle.
    private func dateMark(_ day: PlanDay) -> some View {
        VStack(spacing: 2) {
            Text(Self.weekdayShort.string(from: day.date))
                .blWeekday()
                .foregroundStyle(day.isToday ? BL.textPrimary : BL.textSecondary)
                .lineLimit(1)
            Text(Self.dayNumber.string(from: day.date))
                .font(BLFont.rowNumeral)
                .foregroundStyle(day.isToday ? BL.onAccent : BL.textPrimary)
                .lineLimit(1)
                .frame(minWidth: todayDisc, minHeight: todayDisc)
                .background { if day.isToday { Circle().fill(BL.accent) } }
        }
        .frame(width: max(dateColumn, todayDisc))
    }

    private func detailLine(_ s: Session) -> String {
        if s.state == .done, let done = s.doneMinutes { return "planned \(s.minutes) min, done \(done) min" }
        if s.state == .skipped { return "skipped, left out of this week's totals" }
        return "\(s.minutes) min"
    }

    /// The same changes a session's own menu offers, without opening it.
    @ViewBuilder private func rowMenu(_ s: Session) -> some View {
        if s.engineID != nil {
            switch s.state {
            case .planned:
                Button("Mark done", systemImage: "checkmark.circle") {
                    withAnimation(motion.layout) { engine.recordCompletion(of: s, minutes: s.minutes, markedByHand: true) }
                    markedDone += 1
                }
                Button("Skip", systemImage: "minus.circle", role: .destructive) { change { engine.skip(s) } }
            case .done:
                Button("Not done after all", systemImage: "arrow.uturn.backward") { change { engine.removeCompletion(of: s) } }
            case .skipped:
                Button("Put it back", systemImage: "arrow.uturn.backward") { change { engine.unskip(s) } }
            }
        }
    }

    private func change(_ body: () -> Void) {
        withAnimation(motion.layout, body)
        changed += 1
    }

    private func rowLabel(_ day: PlanDay, _ s: Session) -> String {
        let sport = s.brickSecond.map { "\(s.sport.word) then \($0.word.lowercased())" } ?? s.sport.word
        let dayText = Self.weekday.string(from: day.date) + (day.isToday ? ", today" : "")
        let state: String
        switch s.state {
        case .done: state = s.doneMinutes.map { "done, \($0) minutes of \(s.minutes) planned" } ?? "done"
        case .skipped: state = "skipped, left out of this week's totals"
        case .planned: state = "planned, \(s.minutes) minutes"
        }
        return "\(dayText), \(sport), \(s.name), \(state)"
    }

    /// Rest, said once for a run of days: "Thu 4" or "Thu 4 to Sat 6". VoiceOver reads each day.
    private func restRow(_ days: [PlanDay]) -> some View {
        let first = days.first.map { Self.weekday.string(from: $0.date) } ?? ""
        let last = days.count > 1 ? days.last.map { Self.weekday.string(from: $0.date) } : nil
        let today = days.contains { $0.isToday }
        return HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
            Text(last.map { "\(first) to \($0)" } ?? first)
                .font(BLFont.secondary.monospacedDigit())
                .foregroundStyle(today ? BL.textPrimary : BL.textSecondary)
            if today { Text("today").font(BLFont.secondary).foregroundStyle(BL.textPrimary) }
            Spacer(minLength: BL.Space.s)
            Text("Rest").font(BLFont.secondary).foregroundStyle(BL.textSecondary)
        }
        .groupRow()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(days.map { Self.spokenDay.string(from: $0.date) + ($0.isToday ? ", today" : "") + ", rest" }.joined(separator: ". "))
    }
}
