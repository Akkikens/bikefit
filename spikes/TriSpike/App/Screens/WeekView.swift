import SwiftUI

struct WeekView: View {
    @Binding var playerSession: Session?
    @ScaledMetric(relativeTo: .body) private var dayColumn: CGFloat = 56
    @State private var path: [Session] = []
    @ObservedObject private var engine = EngineAdapter.shared
    /// Weeks from the current one. 0 is this week.
    @State private var offset = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The week on screen. Falls back to this week when the plan changed and the week browsed to is gone.
    private var page: WeekPage? { engine.weekPage(offset: offset) ?? engine.weekPage(offset: 0) }
    private var shownOffset: Int { page?.offset ?? 0 }
    private var days: [PlanDay] { page?.days ?? Demo.week }
    private static let weekday: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE d"; return f }()

    // Footer totals come from the plan, so they always agree with the rows above them.
    private var allSessions: [Session] { days.flatMap(\.sessions) }
    private var plannedMinutes: Int { allSessions.filter { $0.state != .skipped }.reduce(0) { $0 + $1.minutes } }
    private var doneSessions: [Session] { allSessions.filter { $0.state == .done } }
    private var doneMinutes: Int { doneSessions.reduce(0) { $0 + ($1.doneMinutes ?? $1.minutes) } }
    /// Sum of the engine's Load for the sessions done, so this screen and Session detail agree.
    private var loadSoFar: Int { doneSessions.reduce(0) { $0 + $1.loadPoints } }
    private var loadIsEstimated: Bool { doneSessions.contains { $0.loadEstimated } }
    private func hours(_ minutes: Int) -> String { String(format: "%.1f", Double(minutes) / 60) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: BL.Space.m) {
                Text(shownOffset == 0 ? Demo.weekLabel : (page?.title ?? Demo.weekLabel))
                    .font(.largeTitle.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                weekPicker
                VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                    if shownOffset != 0 {
                        if let note = page?.note {
                            Text(note)
                                .font(.subheadline)
                                .foregroundStyle(BL.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .card()
                        }
                    } else if let begins = Demo.model.planBeginsOn {
                        Text("Your race plan starts on \(begins.formatted(.dateTime.day().month(.wide))). Until then, easy base weeks keep you moving.")
                            .font(.subheadline)
                            .foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .card()
                    } else {
                        ArcBar()
                    }
                    VStack(alignment: .leading, spacing: BL.Space.s) {
                        WeekStrip(days: days) { day in
                            if let s = day.sessions.first { path.append(s) }
                        }
                        WeekStripKey()
                    }
                    VStack(spacing: 0) {
                        ForEach(days) { day in
                            if day.sessions.isEmpty {
                                restRow(day)
                            } else {
                                ForEach(day.sessions) { s in
                                    NavigationLink(value: s) { dayRow(day, s) }.buttonStyle(.plain)
                                }
                            }
                            if day.id != days.last?.id { Divider().overlay(BL.separator) }
                        }
                    }
                    .card()
                    ReadoutGrid(items: [
                        Readout(label: "planned", value: hours(plannedMinutes), unit: "hours"),
                        Readout(label: shownOffset < 0 ? "done" : "done so far", value: hours(doneMinutes), unit: "hours"),
                        Readout(label: "Training load", value: "\(loadSoFar)", unit: "points", term: .load, estimated: loadIsEstimated),
                    ])
                    .card()
                }
                }
                .padding(.horizontal, BL.Space.gutter)
                .padding(.top, BL.Space.s)
                .padding(.bottom, BL.Space.l)
            }
            .background(BL.background.ignoresSafeArea())
            .bottomEdgeSolid()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Session.self) { SessionDetailView(session: $0, playerSession: $playerSession) }
        }
    }

    // MARK: Browsing

    /// Earlier and later weeks, one step at a time, with the dates of the week on screen between the arrows.
    private var weekPicker: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            HStack(spacing: BL.Space.s) {
                stepButton(symbol: "chevron.left", label: "Earlier week", enabled: page?.canGoBack ?? false) { move(-1) }
                VStack(spacing: 2) {
                    Text(WeekBrowse.relativeLabel(offset: shownOffset))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(BL.textPrimary)
                    if let range = page?.range, !range.isEmpty {
                        Text(range).blLabel().foregroundStyle(BL.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.updatesFrequently)
                stepButton(symbol: "chevron.right", label: "Later week", enabled: page?.canGoForward ?? false) { move(1) }
            }
            if shownOffset != 0 {
                Button("Back to this week") { set(0) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BL.accent)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
        }
        .sensoryFeedback(.selection, trigger: shownOffset)
    }

    private func stepButton(symbol: String, label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(enabled ? BL.textPrimary : BL.textSecondary.opacity(0.5))
                .frame(width: 44, height: 44)
                .background(BL.surface, in: RoundedRectangle(cornerRadius: BL.Radius.chip, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: BL.Radius.chip, style: .continuous).strokeBorder(BL.separator, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.94, haptic: false))
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func move(_ delta: Int) { set(shownOffset + delta) }

    private func set(_ new: Int) {
        guard engine.weekPage(offset: new) != nil else { return }
        withAnimation(Motion(reduce: reduceMotion).animation(.easeInOut(duration: 0.2))) { offset = new }
        AccessibilityNotification.Announcement("\(WeekBrowse.relativeLabel(offset: new)), \(engine.weekPage(offset: new)?.range ?? "")").post()
    }

    private func dayRow(_ day: PlanDay, _ s: Session) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.weekday.string(from: day.date))
                    .font(.body.weight(.medium))
                    .foregroundStyle(BL.textPrimary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                if day.isToday { Text("today").blLabel().foregroundStyle(BL.textPrimary) }
            }
            .frame(minWidth: dayColumn, alignment: .leading)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: s.sport.symbol()).foregroundStyle(s.sport.ink)
                    if let second = s.brickSecond {
                        Image(systemName: "arrow.right").imageScale(.small).foregroundStyle(BL.textSecondary)
                        Image(systemName: second.symbol()).foregroundStyle(second.ink)
                    }
                    Text(s.name).font(.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ProfileView(steps: s.steps, mode: .state(s.state), height: 22)
                if s.state == .done, let done = s.doneMinutes {
                    Text("planned \(s.minutes) min, done \(done) min").blLabel().foregroundStyle(BL.textSecondary)
                } else if s.state == .skipped {
                    Text("skipped, left out of this week's totals").blLabel().foregroundStyle(BL.textSecondary)
                } else {
                    Text("\(s.minutes) min").blLabel().foregroundStyle(BL.textSecondary)
                }
            }
            Spacer(minLength: 4)
            // The shape says the state on its own; done also gets the success color so a finished week reads at a glance.
            Image(systemName: stateSymbol(s.state))
                .font(.body)
                .foregroundStyle(s.state == .done ? BL.success : (s.state == .skipped ? BL.textSecondary : BL.textPrimary))
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(day, s))
        .accessibilityHint("Opens the session")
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

    private func restRow(_ day: PlanDay) -> some View {
        HStack(spacing: BL.Space.m) {
            Text(Self.weekday.string(from: day.date)).font(.body.weight(.medium)).foregroundStyle(BL.textSecondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: dayColumn, alignment: .leading)
            Image(systemName: "moon.zzz").foregroundStyle(BL.textSecondary)
            Text("Rest").foregroundStyle(BL.textSecondary)
            Spacer()
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func stateSymbol(_ s: SessionState) -> String {
        switch s { case .done: "checkmark.circle.fill"; case .planned: "circle"; case .skipped: "minus.circle" }
    }
}
