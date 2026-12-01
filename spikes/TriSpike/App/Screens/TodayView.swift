import SwiftUI

struct TodayView: View {
    @Binding var playerSession: Session?
    @EnvironmentObject private var player: PhonePlayer
    /// How the athlete tracks workouts decides whether "Send to watch" exists at all.
    @ObservedObject private var setup = UserSetup.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .body) private var profileHeight: CGFloat = 56
    @State private var confirmEase = false
    @ObservedObject private var engine = EngineAdapter.shared
    @ObservedObject private var watch = WatchSender.shared
    @State private var path: [Session] = LaunchArgs.hasFlag("-screenDetail") ? (Demo.smokeSession.map { [$0] } ?? []) : []
    private var days: [PlanDay] { Demo.week }

    /// Today's sessions come from the engine's plan. A rest day has none.
    private var todaySessions: [Session] { days.first(where: { $0.isToday })?.sessions ?? [] }
    private var isRestDay: Bool { todaySessions.isEmpty }
    /// The session the hero card shows: today's first one, or the next one on a rest day (only read for its name).
    private var session: Session { todaySessions.first ?? Demo.nextSession ?? Session(sport: .run, name: "Rest day", purpose: "", steps: [], watchLine: "") }

    private static let dateFormat: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE, MMMM d"; return f }()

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
                    yesterdayCard
                    if isRestDay {
                        restHeader
                    } else {
                        header
                        VStack(alignment: .leading, spacing: BL.Space.m) {
                            heroCard
                            if !pinsActions { actions }
                            alsoToday
                        }
                    }
                    readinessSection
                    weekSection
                }
                .padding(.horizontal, BL.Space.gutter)
                .padding(.top, BL.Space.s)
                .padding(.bottom, BL.Space.l)
            }
            .background(BL.background.ignoresSafeArea())
            .bottomEdgeSolid()
            // At the largest sizes the buttons would sit screens down, so they stay on screen above the tab bar.
            .safeAreaInset(edge: .bottom) {
                if pinsActions && !isRestDay {
                    actions
                        .padding(.horizontal, BL.Space.gutter)
                        .padding(.vertical, BL.Space.s)
                        .background(BL.background)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task {
                // A workout already in Health settles its session before the athlete is asked about it.
                await HealthMatchCoordinator.run()
                await ReadinessCoordinator.shared.refreshAndSync()
            }
            .navigationDestination(for: Session.self) { SessionDetailView(session: $0, playerSession: $playerSession) }
        }
    }

    /// Pinned only while there are buttons to press; the finished-session summary scrolls with the page.
    private var pinsActions: Bool { type.isAccessibilitySize && !isDone }

    // MARK: Yesterday

    /// "Did you do this?" for a session from yesterday that is neither done nor skipped. One answer settles it.
    @ViewBuilder private var yesterdayCard: some View {
        if let s = YesterdayPrompt.session(in: engine.model.yesterday) {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Yesterday").blLabel().foregroundStyle(BL.textSecondary)
                    HStack(spacing: BL.Space.s) {
                        Image(systemName: s.sport.symbol()).foregroundStyle(s.sport.ink)
                        Text(s.name).font(.body.weight(.medium)).foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Text("\(s.minutes) min").blLabel().foregroundStyle(BL.textSecondary)
                    }
                    Text(YesterdayPrompt.question)
                        .font(.headline)
                        .foregroundStyle(BL.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                }
                .accessibilityElement(children: .combine)
                HStack(spacing: BL.Space.m) {
                    Button(YesterdayPrompt.no) { engine.skip(s) }
                        .buttonStyle(SecondaryButtonStyle())
                        .accessibilityHint("Marks yesterday's session skipped. You can put it back from the Week tab.")
                    Button(YesterdayPrompt.yes) {
                        engine.recordCompletion(of: s, minutes: s.minutes, markedByHand: true)
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityHint("Marks yesterday's session done at its planned \(s.minutes) minutes")
                }
            }
            .card()
            .transition(.opacity)
        }
    }

    // MARK: Rest day

    /// Rest day (design spec section 5): a moon chip, the words "Rest day", one sentence, and where the next session is.
    private var restHeader: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            Text(Self.dateFormat.string(from: Date()))
                .font(BLFont.meta)
                .foregroundStyle(BL.textSecondary)
            Label("Rest", systemImage: "moon.zzz")
                .blLabel()
                .foregroundStyle(BL.textSecondary)
            Text("Rest day")
                .font(BLFont.sessionName)
                .foregroundStyle(BL.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("No session today. Your body gets stronger while it rests.")
                .font(BLFont.purpose)
                .foregroundStyle(BL.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            if let tally = weekTally {
                Label(tally + ".", systemImage: "checkmark.circle")
                    .font(BLFont.meta)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let next = Demo.nextSession {
                Button { path.append(next) } label: {
                    HStack(spacing: BL.Space.s) {
                        Image(systemName: next.sport.symbol()).foregroundStyle(next.sport.ink)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Next: \(Demo.dayName(of: next) ?? "this week")").blLabel().foregroundStyle(BL.textSecondary)
                            Text(next.name).font(.body).foregroundStyle(BL.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(BL.textSecondary)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .card()
                .accessibilityHint("Opens the session")
            }
        }
    }

    /// A second session on the same day gets its own row under the main one.
    @ViewBuilder private var alsoToday: some View {
        let others = Array(todaySessions.dropFirst())
        if !others.isEmpty {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                SectionLabel(text: "Also today")
                ForEach(others) { other in
                    Button { path.append(other) } label: {
                        HStack(spacing: BL.Space.s) {
                            Image(systemName: other.sport.symbol()).foregroundStyle(other.sport.ink)
                            Text(other.name).font(.body).foregroundStyle(BL.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            Text("\(other.minutes) min").blLabel().foregroundStyle(BL.textSecondary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .card()
                }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            Text(Self.dateFormat.string(from: Date()))
                .font(BLFont.meta)
                .foregroundStyle(BL.textSecondary)
            HStack(alignment: .center, spacing: BL.Space.s) {
                SportChip(sport: session.sport, second: session.brickSecond)
                Spacer(minLength: BL.Space.s)
                // Swims lead with distance below, so the time is said here: the first thing to know is how long it takes.
                if session.showsDistance && !isDone {
                    Label("about \(session.minutes) min", systemImage: "clock")
                        .font(BLFont.meta)
                        .foregroundStyle(BL.textSecondary)
                        .accessibilityLabel("About \(session.minutes) minutes")
                }
            }
            Text(session.name)
                .font(BLFont.sessionName)
                .foregroundStyle(BL.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let idea = session.idea {
                CompactJargon(term: idea, label: session.ideaLabel, font: BLFont.meta, ink: BL.textSecondary, textHeight: 20)
            }
            Text(session.purpose)
                .font(BLFont.purpose)
                .foregroundStyle(BL.textPrimary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Hero card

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
        var s = "\(session.name), \(lead.label) \(lead.value) \(spoken(lead.unit))"
        if let t = session.headlineTarget { s += ", \(session.targetLabel) \(t.value) \(spoken(t.unit))" }
        return s
    }

    /// The reason line is a sibling of the card button, never nested in it, so VoiceOver reaches both
    /// and a tap on the reason expands the rule instead of opening the session.
    private var heroCard: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            Button { path.append(session) } label: {
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    ProfileView(steps: session.steps, mode: isDone ? .state(.done) : (session.state == .skipped ? .state(.skipped) : .structure), height: profileHeight, showRepeats: true)
                    if !isDone { ProfileLegend(steps: session.steps) }
                    readouts
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(heroLabel)
            .accessibilityHint("Opens the session")
            if let r = session.reason {
                Divider().overlay(BL.separator)
                if let rule = session.reasonRule { ReasonLine(text: r, rule: rule) } else { ReasonLine(text: r) }
            }
        }
        .card()
        .signatureTick()
    }

    /// Both labels share one line and both values share one baseline: the labels sit in their own row,
    /// the values in a second row aligned on the last text baseline.
    private var readouts: some View {
        Grid(alignment: .leading, horizontalSpacing: 0, verticalSpacing: 2) {
            GridRow {
                Text(lead.label).blLabel().foregroundStyle(BL.textSecondary)
                if session.headlineTarget != nil {
                    Text(session.targetLabel).blLabel().foregroundStyle(BL.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            GridRow(alignment: .lastTextBaseline) {
                HStack(alignment: .lastTextBaseline, spacing: 2) {
                    Text(lead.value).font(BLFont.readoutValue).foregroundStyle(BL.textPrimary)
                    Text(lead.unit).font(BLFont.unit).foregroundStyle(BL.textSecondary)
                }
                if let t = session.headlineTarget {
                    HStack(alignment: .lastTextBaseline, spacing: 2) {
                        Text(t.value).font(BLFont.largeValue).foregroundStyle(session.sport.ink)
                        Text(t.unit).font(BLFont.unit).foregroundStyle(BL.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Actions

    @ViewBuilder private var actions: some View {
        if let done = doneMinutes {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Label("Done. \(done) min.", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(BL.success)
                    .accessibilityLabel("Done. \(done) minutes.")
                ReadoutGrid(items: [
                    Readout(label: "planned", value: "\(session.minutes)", unit: "min"),
                    Readout(label: "done", value: "\(done)", unit: "min"),
                    Readout(label: "Training load", value: "\(session.loadPoints)", unit: "points", term: .load, estimated: session.loadEstimated),
                ])
                .card()
                if let note = resultNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(BL.textSecondary)
                }
                if let tally = weekTally {
                    Text(tally + (nextLine.map { ". \($0)" } ?? "."))
                        .font(.footnote)
                        .foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let card = shareData { ShareCardButton(data: card) }
                if let upload = stravaUpload { StravaShareButton(upload: upload) }
            }
            .transition(.opacity)
            .sensoryFeedback(.success, trigger: result != nil) { _, now in now }
        } else if session.state == .skipped {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Label("You skipped this one.", systemImage: "minus.circle")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(BL.textPrimary)
                Button("Put it back on the plan") { engine.unskip(session) }
                    .buttonStyle(SecondaryButtonStyle())
            }
        } else {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                if setup.canSendToWatch { watchActions } else { phoneActions }
                if let note = discardedNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// "Next: Thursday, Easy ride", so a finished day still points somewhere.
    private var nextLine: String? {
        guard let next = Demo.nextSession, next.engineID != session.engineID, next.state == .planned,
              let day = Demo.dayName(of: next), day != "today" else { return nil }
        return "Next: \(day), \(next.name)."
    }

    /// Apple Watch: sending the session to the wrist is the main action, the phone is the alternative.
    /// The confirmation comes from the watch's schedule, never from the tap alone.
    private var watchActions: some View {
        let key = session.engineID ?? session.name
        let idle = WatchSender.shared.state(for: key) == .idle
        return VStack(spacing: BL.Space.m) {
            WatchSendControl(key: key, title: "Send to watch", scheduledFor: session.scheduledDate ?? Demo.today) {
                engine.workoutPlans(for: session)
            }
            if idle {
                Button { playerSession = session } label: {
                    Label("Start on phone", systemImage: "iphone")
                }
                .buttonStyle(SecondaryButtonStyle())
            } else {
                Button { playerSession = session } label: {
                    Label("Start on phone", systemImage: "iphone")
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    /// WHOOP, Garmin, another device or phone only: there is no watch to send to, so the phone guides the session.
    private var phoneActions: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            Button { playerSession = session } label: {
                Label("Start on phone", systemImage: "iphone")
            }
            .buttonStyle(PrimaryButtonStyle())
            Text(FollowCard.short(for: setup.followDevice))
                .font(.footnote)
                .foregroundStyle(BL.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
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

    // MARK: Ease the week

    private var hasSessionsLeft: Bool { days.contains { $0.sessions.contains { $0.state == .planned } } }

    @ViewBuilder private var easeControl: some View {
        if engine.model.weekEased {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                Label("You made the rest of this week easier.", systemImage: "leaf")
                    .font(.subheadline.weight(.medium)).foregroundStyle(BL.textPrimary)
                Button("Undo, go back to the plan") { engine.undoEaseCurrentWeek() }
                    .font(.subheadline).foregroundStyle(BL.accent).frame(minHeight: 44)
            }
        } else if hasSessionsLeft {
            Button { confirmEase = true } label: { Label("This week feels too hard", systemImage: "leaf") }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityHint("Makes the sessions you have not done yet this week easier")
        }
    }

    // MARK: Readiness

    /// One plain line about last night. Hidden when no connected device can supply sleep or heart data.
    @ViewBuilder private var readinessSection: some View {
        let m = engine.model
        if let line = ReadinessPlainCopy.line(assessment: m.readiness, event: m.readinessEvent, kept: m.readinessKept,
                                              hasSources: setup.data.hasRecoverySource) {
            ReadinessLineView(model: line) {
                ReadinessCoordinator.shared.keepPlannedSession(on: Demo.today)
            }
        }
    }

    // MARK: Week

    /// The strip and the engine note read as one unit, so the note follows the strip at a short gap.
    private var weekSection: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "This week", trailing: Demo.weekLabel)
                WeekStrip(days: days) { day in
                    if let s = day.sessions.first { path.append(s) }
                }
            }
            Text(engineNote)
                .font(.footnote)
                .foregroundStyle(BL.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            easeControl
        }
        .confirmationDialog("Make the rest of this week easier?", isPresented: $confirmEase, titleVisibility: .visible) {
            Button("Make it easier") { engine.easeCurrentWeek() }
            Button("Keep the plan", role: .cancel) {}
        } message: {
            Text(EaseWeek.confirmMessage)
        }
    }
}
