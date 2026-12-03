import SwiftUI

struct TodayView: View {
    @Binding var playerSession: Session?
    @EnvironmentObject private var player: PhonePlayer
    /// How the athlete tracks workouts decides whether "Send to watch" exists at all.
    @ObservedObject private var setup = UserSetup.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .body) private var profileHeight: CGFloat = 104
    @ScaledMetric(relativeTo: .largeTitle) private var doneSize: CGFloat = 56
    @ScaledMetric(relativeTo: .body) private var rowChartWidth: CGFloat = 48
    @ScaledMetric(relativeTo: .body) private var restDisc: CGFloat = 36
    /// The device sentence under Start is a first-run hint: it goes once one session has been finished.
    @AppStorage("today.followHintDone") private var followHintDone = false
    @Namespace private var zoom
    /// True when the open session was reached by tapping the plate, so only that push zooms out of it.
    @State private var openedFromPlate = false
    @State private var platePressed = false
    /// Whether the finished chart has been inked in. A session already done when the screen opens is drawn finished.
    @State private var inked: Bool = Demo.todaySessions.first?.state == .done
    @State private var finished = 0
    @State private var selected = 0
    @State private var answeredYes = 0
    @ObservedObject private var engine = EngineAdapter.shared
    @ObservedObject private var watch = WatchSender.shared
    @State private var path: [Session] = LaunchArgs.hasFlag("-screenDetail") ? (Demo.smokeSession.map { [$0] } ?? []) : []
    private var days: [PlanDay] { Demo.week }

    /// Today's sessions come from the engine's plan. A rest day has none.
    private var todaySessions: [Session] { days.first(where: { $0.isToday })?.sessions ?? [] }
    private var isRestDay: Bool { todaySessions.isEmpty }
    /// The session the hero card shows: today's first one, or the next one on a rest day (only read for its name).
    private var session: Session { todaySessions.first ?? Demo.nextSession ?? Session(sport: .run, name: "Rest day", purpose: "", steps: [], watchLine: "") }

    private static let dateFormat: DateFormatter = { let f = DateFormatter(); f.dateFormat = "MMMM d"; return f }()
    private static let weekdayFormat: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE"; return f }()

    private var motion: Motion { Motion(reduce: reduceMotion) }
    /// "December 2, week 1 of 13". The weekday is the navigation title.
    private var dateLine: String {
        let week = Demo.weekLabel
        return Self.dateFormat.string(from: Demo.today) + ", " + week.prefix(1).lowercased() + week.dropFirst()
    }
    /// One name for the session across rebuilds of the plan, for the zoom into Session detail.
    private var plateID: String { session.engineID ?? session.name }

    /// What the phone player just did with today's session, while the app stays open. Cleared by the next start,
    /// and gone after a relaunch, so it is only used for the extras (the Health note, the Strava start time).
    private var liveResult: PhonePlayer.Result? {
        guard let r = player.lastResult, r.name == session.name, r.engineID == session.engineID else { return nil }
        return r
    }
    /// True when the player result is a real run: at least a minute, and not ended without saving.
    private func counts(_ r: PhonePlayer.Result) -> Bool { r.recorded && r.seconds >= PhonePlayer.minimumRecordedSeconds }
    /// The player result that counts as a finished session. It only counts while the plan still holds the completion,
    /// so a session taken back with "Not done after all" does not stay done here.
    private var result: PhonePlayer.Result? {
        guard let r = liveResult, counts(r), session.state == .done || session.engineID == nil else { return nil }
        return r
    }
    /// Done comes from the saved completion, so it survives a relaunch, another session and a session marked done by hand.
    private var isDone: Bool { session.state == .done || result != nil }
    private var doneMinutes: Int? {
        guard isDone else { return nil }
        if let r = result { return Int((r.seconds / 60).rounded()) }
        return session.doneMinutes ?? session.minutes
    }

    /// Plain confirmation, only claiming what actually happened: finished or ended early, and whether Health has it.
    /// After a relaunch the Health outcome is no longer known, so nothing is said about it.
    private var resultNote: String? {
        if let r = result {
            let ended = r.completed ? "" : "Ended early. "
            return ended + (r.saved ? "Saved to Health." : "Not saved to Health.")
        }
        if session.matchedFromHealth { return "Matched to a workout in Health." }
        if session.markedByHand { return "You marked this one done." }
        return session.endedEarly ? "Ended early." : nil
    }

    /// A start that did not count: stopped in the first minute, or ended without saving. The Start button stays.
    private var discardedNote: String? {
        guard !isDone, let r = liveResult, !counts(r) else { return nil }
        return r.seconds < PhonePlayer.minimumRecordedSeconds
            ? "Stopped in the first minute. Nothing was recorded."
            : "Ended without saving. Nothing was recorded."
    }

    /// "3 of 5 sessions done this week", counting what is still on the plan.
    private var weekTally: String? {
        let all = days.flatMap(\.sessions).filter { $0.state != .skipped }
        guard !all.isEmpty else { return nil }
        let done = all.filter { $0.state == .done }.count
        return "\(done) of \(all.count) \(all.count == 1 ? "session" : "sessions") done this week"
    }

    /// Sessions in the week that a rule changed. The reason line on a session is the signal.
    private var changesThisWeek: Int { days.flatMap(\.sessions).filter { $0.reason != nil }.count }
    private var engineNote: String {
        if let problem = Demo.planProblem { return problem }
        switch changesThisWeek {
        case 0: return "Your plan has no changes this week."
        case 1: return "Your plan has one change this week. The session says why."
        default: return "Your plan has \(changesThisWeek) changes this week. Each session says why."
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                    VStack(alignment: .leading, spacing: BL.Space.l) {
                        intro
                        if isRestDay {
                            restHeader
                        } else {
                            VStack(alignment: .leading, spacing: BL.Space.cardGap) {
                                plate
                                actions
                            }
                        }
                    }
                    if isRestDay { nextSection } else { alsoToday }
                    yesterdayCard
                    weekSection
                }
                .padding(.horizontal, BL.Space.gutter)
                .padding(.top, BL.Space.xs)
                .padding(.bottom, BL.Space.xl)
            }
            .shotScroll()
            .background(BL.background.ignoresSafeArea())
            .bottomEdgeSolid()
            // At the largest sizes the buttons would sit screens down, so the way to start stays on screen above the tab bar.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if pinsActions {
                    PinnedActionBar {
                        SessionActions(session: session, playerSession: $playerSession, showsMarkDone: false, inBar: true) { markDone() }
                    }
                }
            }
            .navigationTitle(Self.weekdayFormat.string(from: Demo.today))
            .toolbarTitleDisplayMode(.large)
            .task {
                // A workout already in Health settles its session before the athlete is asked about it.
                await HealthMatchCoordinator.run()
                await ReadinessCoordinator.shared.refreshAndSync()
            }
            .navigationDestination(for: Session.self) { opened in
                let detail = SessionDetailView(session: opened, playerSession: $playerSession)
                // Only the plate zooms into its session. The week strip and the rows push the ordinary way.
                if openedFromPlate && !reduceMotion && (opened.engineID ?? opened.name) == plateID {
                    detail.navigationTransition(.zoom(sourceID: plateID, in: zoom))
                } else {
                    detail
                }
            }
            // The one authored moment: a finished session inks its chart in, once, with a success tap on the same frame.
            .onChange(of: isDone) { _, done in
                if done {
                    followHintDone = true
                    inkIn(haptic: true)
                } else {
                    inked = false
                }
            }
            .onChange(of: playerSession == nil) { _, closed in
                if closed { inkIn(after: .milliseconds(350), haptic: true) }
            }
            .onChange(of: path.isEmpty) { _, back in
                if back { inkIn(after: .milliseconds(350), haptic: false) }
            }
            .onChange(of: plateID) { _, _ in inked = isDone }
            .sensoryFeedback(.success, trigger: finished)
            .sensoryFeedback(.success, trigger: answeredYes)
            .sensoryFeedback(.selection, trigger: selected)
        }
    }

    /// Pinned only while there is a session to start; everything else scrolls with the page.
    private var pinsActions: Bool { type.isAccessibilitySize && !isRestDay && !isDone && session.state == .planned }

    /// Done, skip, put back, ease and undo move the page gently instead of cutting.
    private func change(_ body: () -> Void) { withAnimation(motion.layout, body) }

    private func open(_ s: Session, fromPlate: Bool = false) {
        openedFromPlate = fromPlate
        path.append(s)
    }

    /// The same call Session detail makes. The success tap comes with the chart inking in.
    private func markDone() {
        change { engine.recordCompletion(of: session, minutes: session.minutes, markedByHand: true) }
    }

    /// Fills the finished chart from the left, once, and only while Today is the screen being looked at: a session
    /// finished in the player or marked done in Session detail inks in when the athlete comes back.
    private func inkIn(after delay: Duration? = nil, haptic: Bool) {
        guard isDone, !inked, path.isEmpty, playerSession == nil else { return }
        Task { @MainActor in
            if let delay { try? await Task.sleep(for: delay) }
            guard isDone, !inked else { return }
            withAnimation(motion.draw) { inked = true }
            if haptic { finished += 1 }
        }
    }

    // MARK: Date and readiness

    /// The date and week in one line, and under it the readiness line. The weekday is the title above.
    private var intro: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            Text(dateLine)
                .font(BLFont.secondary)
                .foregroundStyle(BL.textSecondary)
            readinessSection
        }
    }

    /// One plain line about last night. Hidden when no connected device can supply sleep or heart data.
    @ViewBuilder private var readinessSection: some View {
        let m = engine.model
        if let line = ReadinessPlainCopy.line(assessment: m.readiness, event: m.readinessEvent, kept: m.readinessKept,
                                              hasSources: setup.data.hasRecoverySource) {
            ReadinessLineView(model: line) {
                change { ReadinessCoordinator.shared.keepPlannedSession(on: Demo.today) }
                selected += 1
            }
        }
    }

    // MARK: Yesterday

    /// "Did you do this?" for a session from yesterday that is neither done nor skipped. One answer settles it.
    @ViewBuilder private var yesterdayCard: some View {
        if let s = YesterdayPrompt.session(in: engine.model.yesterday) {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text("Yesterday: \(s.name)")
                        .font(BLFont.headline)
                        .foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(YesterdayPrompt.question)
                        .font(BLFont.body)
                        .foregroundStyle(BL.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                .accessibilityElement(children: .combine)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: BL.Space.s) { yesterdayNo(s); yesterdayYes(s) }
                    VStack(alignment: .leading, spacing: BL.Space.s) { yesterdayNo(s); yesterdayYes(s) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .group()
            .transition(.opacity)
        }
    }

    private func yesterdayNo(_ s: Session) -> some View {
        Button(YesterdayPrompt.no) {
            change { engine.skip(s) }
            selected += 1
        }
        .buttonStyle(SecondaryButtonStyle(compact: true))
        .accessibilityHint("Marks yesterday's session skipped. You can put it back from the Week tab.")
    }

    private func yesterdayYes(_ s: Session) -> some View {
        Button(YesterdayPrompt.yes) {
            change { engine.recordCompletion(of: s, minutes: s.minutes, markedByHand: true) }
            answeredYes += 1
        }
        .buttonStyle(SecondaryButtonStyle(compact: true))
        .accessibilityHint("Marks yesterday's session done at its planned \(s.minutes) minutes")
    }

    // MARK: Rest day

    /// Rest day: no plate. The words "Rest day" and one sentence; the next session follows as a row.
    private var restHeader: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            HStack(alignment: .top, spacing: BL.Space.m) {
                Image(systemName: "moon.zzz.fill")
                    .font(BLFont.headline)
                    .foregroundStyle(BL.textSecondary)
                    .frame(width: restDisc, height: restDisc)
                    .background(BL.controlFill, in: Circle())
                    .accessibilityHidden(true)
                Text("Rest day")
                    .font(BLFont.title)
                    .foregroundStyle(BL.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Text("No session today. Your body gets stronger while it rests.")
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Where the next session is, so a rest day still points somewhere.
    @ViewBuilder private var nextSection: some View {
        if let next = Demo.nextSession {
            VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                SectionHeading("Next: \(Demo.dayName(of: next) ?? "this week")")
                RowGroup(dividerInset: rowDividerInset, padded: false) { sessionRow(next) }
            }
        }
    }

    /// A second session on the same day gets its own row under the main one.
    @ViewBuilder private var alsoToday: some View {
        let others = Array(todaySessions.dropFirst())
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                SectionHeading("Also today")
                RowGroup(dividerInset: rowDividerInset, padded: false) {
                    ForEach(others) { other in sessionRow(other) }
                }
            }
        }
    }

    /// Dividers start at the text, past the sport disc.
    private var rowDividerInset: CGFloat { BL.Space.rowH + 28 + BL.Space.m }

    /// A session as a row that opens it: sport, name, how long, its small chart and how far along it is.
    private func sessionRow(_ s: Session) -> some View {
        Button { open(s) } label: {
            HStack(spacing: BL.Space.m) {
                SportDisc(sport: s.sport, second: s.brickSecond, size: 28)
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    Text(s.name).font(BLFont.headline).foregroundStyle(BL.textPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(s.minutes) min").font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                        .accessibilityLabel("\(s.minutes) minutes")
                }
                Spacer(minLength: BL.Space.s)
                if !type.isAccessibilitySize {
                    ProfileView(steps: s.steps, mode: .state(s.state), height: 28, compact: true)
                        .frame(width: rowChartWidth)
                        .accessibilityHidden(true)
                }
                StateMark(state: s.state)
            }
            .groupRow()
        }
        .buttonStyle(CardPressStyle(radius: 0))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the session")
    }

    // MARK: The plate

    /// The left readout: what the athlete did once the player ended, distance for a swim, else time.
    private var lead: (label: String, value: String, unit: String) {
        if let done = doneMinutes { return ("done", "\(done)", "min") }
        if session.showsDistance, let m = session.totalMeters { return ("distance", "\(m)", "m") }
        return ("duration", "\(session.minutes)", "min")
    }

    /// Units as VoiceOver should say them.
    private func spoken(_ unit: String) -> String {
        switch unit {
        case "min": return "minutes"
        case "m": return "meters"
        case "per 100 m": return "per 100 meters"
        case "per km": return "per kilometer"
        default: return unit
        }
    }

    private var heroLabel: String {
        if let done = doneMinutes { return "\(session.name). Done. \(done) minutes." }
        var s = "\(session.name), \(lead.label) \(lead.value) \(spoken(lead.unit))"
        if session.showsDistance { s += ", about \(session.minutes) minutes" }
        if let t = session.headlineTarget { s += ", \(session.targetLabel) \(t.value) \(spoken(t.unit))" }
        return s
    }

    /// Today's session on the one dark plate: the name and its chart lead, a readout supports them. The reason
    /// line and the readouts of a finished session are siblings of the plate's button, never nested in it, so
    /// VoiceOver reaches each and a tap on a link explains it instead of opening the session.
    private var plate: some View {
        Plate {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Button { open(session, fromPlate: true) } label: {
                    VStack(alignment: .leading, spacing: BL.Space.m) {
                        HStack(alignment: .top, spacing: BL.Space.m) {
                            SportDisc(sport: session.sport, second: session.brickSecond, size: 36)
                            Text(session.name)
                                .font(BLFont.title)
                                .foregroundStyle(BL.onPlate)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        // At the largest text sizes the purpose would fill the screen, so the chart and the target
                        // come first and the purpose follows them.
                        if !type.isAccessibilitySize { purpose }
                        chart
                        if !isDone { plannedReadouts }
                        if type.isAccessibilitySize { purpose }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlatePressStyle(pressed: $platePressed))
                .accessibilityLabel(heroLabel)
                .accessibilityHint("Opens the session")
                .accessibilityAddTraits(.isHeader)
                if let done = doneMinutes { doneReadouts(done) }
                if let r = session.reason {
                    Rectangle().fill(BL.plateRaised).frame(height: 1).accessibilityHidden(true)
                    if let rule = session.reasonRule { ReasonLine(text: r, rule: rule) } else { ReasonLine(text: r) }
                }
            }
        }
        // The whole plate answers the finger, not only the part that is the button.
        .opacity(platePressed ? 0.9 : 1)
        .scaleEffect(platePressed && !reduceMotion ? 0.985 : 1)
        .animation(platePressed ? motion.pressIn : motion.pressOut, value: platePressed)
        .matchedTransitionSource(id: plateID, in: zoom)
    }

    private var purpose: some View {
        Text(session.purpose)
            .font(BLFont.body)
            .foregroundStyle(BL.onPlate)
            .multilineTextAlignment(.leading)
            // Two lines on the plate; the whole purpose is in the session, one tap away.
            .lineLimit(type.isAccessibilitySize ? nil : 2)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The session as a chart. A finished session draws solid over the structure, revealed from the left once;
    /// under Reduce Motion it fades in instead.
    private var chart: some View {
        ProfileView(steps: session.steps, mode: session.state == .skipped ? .state(.skipped) : .structure,
                    height: profileHeight, onBlack: true, showRepeats: true)
            .accessibilityHidden(isDone)
            .overlay {
                if isDone {
                    ProfileView(steps: session.steps, mode: .state(.done), height: profileHeight, onBlack: true, showRepeats: true)
                        .background(BL.plate)
                        .mask(alignment: .leading) {
                            Rectangle().scaleEffect(x: inked || reduceMotion ? 1 : 0, anchor: .leading)
                        }
                        .opacity(inked || !reduceMotion ? 1 : 0)
                }
            }
    }

    private typealias Figure = (label: String, value: String, unit: String)

    /// The headline figure first (the target, or time or distance when there is none), then what the name does
    /// not already say: a swim's distance, and the time when the name leaves it out.
    private var figures: [Figure] {
        let stated = session.name.contains("\(session.minutes) min")
        let leadIsTime = lead.label == "duration"
        var rest: [Figure] = []
        if session.headlineTarget != nil, !(leadIsTime && stated) { rest.append(lead) }
        if !leadIsTime && !stated { rest.append(("duration", "\(session.minutes)", "min")) }
        let head: Figure = session.headlineTarget.map { (session.targetLabel, $0.value, $0.unit) } ?? lead
        return [head] + rest
    }

    private func readout(_ f: Figure, large: Bool = false, trailing: Bool = false) -> Readout {
        Readout(label: f.label, value: f.value, unit: f.unit,
                valueFont: large ? BLFont.numeralL : BLFont.numeralM, alignment: trailing ? .trailing : .leading)
    }

    /// One row on a shared first baseline. It stacks when the row is too narrow or the text very large.
    @ViewBuilder private var plannedReadouts: some View {
        let all = figures
        let rest = Array(all.dropFirst())
        if rest.isEmpty {
            readout(all[0], large: true)
        } else if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                readout(all[0], large: true)
                ForEach(rest, id: \.label) { readout($0) }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: BL.Space.l) {
                    readout(all[0], large: true)
                    Spacer(minLength: 0)
                    ForEach(rest, id: \.label) { readout($0, trailing: true) }
                }
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    readout(all[0], large: true)
                    HStack(alignment: .firstTextBaseline, spacing: BL.Space.xl) {
                        ForEach(rest, id: \.label) { readout($0) }
                    }
                }
            }
        }
    }

    /// A finished session: the minutes done lead, then what was planned and the training load.
    @ViewBuilder private func doneReadouts(_ done: Int) -> some View {
        let big = VStack(alignment: .leading, spacing: BL.Space.xs) {
            HStack(alignment: .lastTextBaseline, spacing: BL.Space.xs) {
                Text("\(done)")
                    .font(BLFont.display(doneSize))
                    .tracking(BLFont.displayTracking)
                    .foregroundStyle(BL.onPlate)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("min").font(BLFont.unit).foregroundStyle(BL.onPlateSecondary)
            }
            Text("done").font(BLFont.label).foregroundStyle(BL.onPlateSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Done. \(done) minutes.")
        let planned = Readout(label: "planned", value: "\(session.minutes)", unit: "min")
        let load = Readout(label: "Training load", value: "\(session.loadPoints)", unit: "points", term: .load, estimated: session.loadEstimated)
        if type.isAccessibilitySize {
            VStack(alignment: .leading, spacing: BL.Space.m) { big; planned; load }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: BL.Space.l) {
                    big
                    Spacer(minLength: 0)
                    planned
                    load
                }
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    big
                    ReadoutGrid(items: [planned, load])
                }
            }
        }
    }

    // MARK: Actions

    @ViewBuilder private var actions: some View {
        if isDone {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                if let note = resultNote {
                    Text(note)
                        .font(BLFont.body)
                        .foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let tally = weekTally {
                    Text(tally + (nextLine.map { ". \($0)" } ?? "."))
                        .font(BLFont.body)
                        .foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let card = shareData { ShareCardButton(data: card) }
                if let upload = stravaUpload { StravaShareButton(upload: upload) }
            }
            .padding(.top, BL.Space.xs)
            .transition(.opacity)
        } else if session.state == .skipped {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Label("You skipped this one.", systemImage: "minus.circle")
                    .font(BLFont.headline)
                    .foregroundStyle(BL.textPrimary)
                Button("Put it back on the plan") {
                    change { engine.unskip(session) }
                    selected += 1
                }
                .buttonStyle(SecondaryButtonStyle())
            }
            .padding(.top, BL.Space.xs)
            .transition(.opacity)
        } else {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                // At the largest text sizes the way to start is pinned below; Mark done stays here with the notes.
                SessionActions(session: session, playerSession: $playerSession, showsStart: !pinsActions) { markDone() }
                if let note = discardedNote {
                    Text(note)
                        .font(BLFont.caption)
                        .foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !setup.canSendToWatch && !followHintDone {
                    Text(FollowCard.short(for: setup.followDevice))
                        .font(BLFont.caption)
                        .foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .transition(.opacity)
        }
    }

    /// "Next: Thursday, Easy ride", so a finished day still points somewhere.
    private var nextLine: String? {
        guard let next = Demo.nextSession, next.engineID != session.engineID, next.state == .planned,
              let day = Demo.dayName(of: next), day != "today" else { return nil }
        return "Next: \(day), \(next.name)."
    }

    // MARK: Share

    /// The share card for the session just finished: only what is on this screen.
    private var shareData: ShareCardData? {
        guard let done = doneMinutes else { return nil }
        let others = days.flatMap(\.sessions).filter { $0.state == .done && $0.engineID != session.engineID }
        let minutes = others.reduce(0) { $0 + ($1.doneMinutes ?? 0) } + done
        return ShareCards.session(
            name: session.name, sport: session.sport, brickSecond: session.brickSecond, minutes: done,
            finishedInFull: result?.completed ?? !session.endedEarly, distanceMeters: session.showsDistance ? session.totalMeters : nil,
            target: session.headlineTarget, targetEstimated: session.targetsEstimated,
            weekDoneMinutes: minutes, weekDoneSessions: others.count + 1, weekLabel: Demo.weekLabel, date: result?.startedAt ?? session.scheduledDate ?? Date())
    }

    /// What Strava would receive for the session just finished.
    private var stravaUpload: StravaUpload? {
        guard let r = result else { return nil }
        let start = r.startedAt ?? Date().addingTimeInterval(-r.seconds)
        return StravaUpload(
            key: (session.engineID ?? session.name) + "|" + String(Int(start.timeIntervalSince1970)),
            name: session.name, sport: session.sport, isBrick: session.brickSecond != nil,
            start: start, elapsedSeconds: Int(r.seconds.rounded()))
    }

    // MARK: Week

    /// The strip, the tally and any news about the plan read as one unit.
    private var weekSection: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                SectionHeading("This week", trailing: Demo.weekLabel)
                WeekStrip(days: days) { day in
                    if let s = day.sessions.first { open(s) }
                }
            }
            // A finished day already says the tally under its plate.
            if let tally = weekTally, isRestDay || !isDone {
                Text(tally + ".")
                    .font(BLFont.secondary)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            // The note shows only when it carries news: a problem with the plan, or a session a rule changed.
            if Demo.planProblem != nil || changesThisWeek > 0 {
                Text(engineNote)
                    .font(BLFont.caption)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            easeControl
        }
    }

    // MARK: Ease the week

    /// Making the week easier now starts from the Week tab and from a session's menu. What stays here is the
    /// line that says it happened, and the way back.
    @ViewBuilder private var easeControl: some View {
        if engine.model.weekEased {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                Label("You made the rest of this week easier.", systemImage: "leaf")
                    .font(BLFont.headline)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Undo, go back to the plan") {
                    change { engine.undoEaseCurrentWeek() }
                    selected += 1
                }
                .buttonStyle(LinkButtonStyle())
            }
            .transition(.opacity)
        }
    }
}

/// Reports the press of the plate's button, so the whole plate can answer it.
private struct PlatePressStyle: ButtonStyle {
    @Binding var pressed: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, now in pressed = now }
    }
}
