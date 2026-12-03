import SwiftUI

struct SessionDetailView: View {
    /// The session as it was when the screen opened. The screen reads `session`, the plan's current copy.
    private var opened: Session
    @Binding var playerSession: Session?
    @ObservedObject private var engine = EngineAdapter.shared
    @State private var changed = 0

    init(session: Session, playerSession: Binding<Session?>) {
        opened = session
        _playerSession = playerSession
    }

    /// Fresh from the plan, so Mark done, Skip and their undo show at once.
    private var session: Session { engine.current(opened) }
    /// Decides between the Apple Watch card and the "how you will follow this" card.
    @ObservedObject private var setup = UserSetup.shared
    @State private var confirmEase = false
    @ScaledMetric(relativeTo: .body) private var profileHeight: CGFloat = 168

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var type
    @ScaledMetric(relativeTo: .footnote) private var stepNumberWidth: CGFloat = 18
    /// True once the name has scrolled under the bar, so the bar says it only then.
    @State private var nameScrolledAway = false
    @State private var markedDone = 0

    private var motion: Motion { Motion(reduce: reduceMotion) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    HStack(alignment: .top, spacing: BL.Space.m) {
                        SportDisc(sport: session.sport, second: session.brickSecond, size: 36)
                        Text(session.name).font(BLFont.title).foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Text(session.purpose).font(BLFont.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let idea = session.idea {
                        JargonText(term: idea, label: session.ideaLabel, font: BLFont.secondary, ink: BL.textSecondary)
                    }
                    stateLine
                }

                Plate {
                    VStack(alignment: .leading, spacing: BL.Space.l) {
                        ProfileView(steps: session.steps, mode: .structure, height: profileHeight, ruler: true, onBlack: true, showRepeats: true)
                        ProfileLegend(steps: session.steps, onBlack: true)
                        ReadoutGrid(items: readouts, maxColumns: 2)
                    }
                }

                feelBlock

                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    SectionHeading("Steps", trailing: "\(numberedStepCount) steps")
                    RowGroup(dividerInset: BL.Space.rowH + stepNumberWidth + BL.Space.m, padded: false) {
                        ForEach(Array(groupedRows.enumerated()), id: \.offset) { _, row in
                            switch row {
                            case .single(let n, let step):
                                StepRow(number: n, step: step).stepRowPadding()
                            case .repeatSet(let n, let count, let work, let rest):
                                // The bracket spans only the repeated rows and starts below the count, so it never
                                // touches the label.
                                VStack(alignment: .leading, spacing: 0) {
                                    Text("Repeat \(count) times").font(BLFont.label).foregroundStyle(BL.textSecondary)
                                        .padding(.top, BL.Space.m)
                                    VStack(spacing: 0) {
                                        StepRow(number: n, step: work, indented: true)
                                        if let rest { StepRow(number: n + 1, step: rest, indented: true) }
                                    }
                                    .overlay(alignment: .leading) {
                                        Rectangle().fill(BL.textSecondary).frame(width: 1).padding(.vertical, BL.Space.s)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .stepRowPadding()
                            }
                        }
                    }
                    phaseLine.padding(.top, BL.Space.xs)
                }

                if setup.canSendToWatch {
                    WatchCard(line: session.watchLine)
                } else {
                    FollowCard(tracker: setup.followDevice)
                }
            }
            .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.s)
            .padding(.bottom, BL.Space.xl)
        }
        .shotScroll()
        .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 48 } action: { _, away in
            nameScrolledAway = away
        }
        .background(BL.background.ignoresSafeArea())
        // The same actions as Today, in reach of the thumb. A finished or skipped session has nothing to start.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if session.state == .planned {
                PinnedActionBar {
                    SessionActions(session: session, playerSession: $playerSession, inBar: true) { markDone() }
                }
                .transition(.opacity)
            }
        }
        .navigationTitle(session.name)
        .toolbarTitleDisplayMode(.inline)
        .confirmationDialog("Make the rest of this week easier?", isPresented: $confirmEase, titleVisibility: .visible) {
            Button("Make it easier") { withAnimation(motion.layout) { EngineAdapter.shared.easeCurrentWeek() } }
            Button("Keep the plan", role: .cancel) {}
        } message: {
            Text(EaseWeek.confirmMessage)
        }
        .toolbar {
            // The name is on the page; the bar repeats it only after it has scrolled away.
            ToolbarItem(placement: .principal) {
                Text(session.name).font(BLFont.headline).foregroundStyle(BL.textPrimary).lineLimit(1)
                    .opacity(nameScrolledAway ? 1 : 0)
                    .animation(motion.quick, value: nameScrolledAway)
                    .accessibilityHidden(true)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    // Only actions that do something. A session from a player test has no place in the plan.
                    if session.engineID != nil {
                        switch session.state {
                        case .planned:
                            Button("Mark done", systemImage: "checkmark.circle") { markDone() }
                            Button("Skip", systemImage: "minus.circle", role: .destructive) {
                                change { engine.skip(session) }
                            }
                        case .done:
                            Button("Not done after all", systemImage: "arrow.uturn.backward") {
                                change { engine.removeCompletion(of: session) }
                            }
                        case .skipped:
                            Button("Put back on the plan", systemImage: "arrow.uturn.backward") {
                                change { engine.unskip(session) }
                            }
                        }
                    }
                    Button("This week feels too hard", systemImage: "leaf") { confirmEase = true }
                } label: { Image(systemName: "ellipsis.circle").accessibilityLabel("More") }
                .sensoryFeedback(.selection, trigger: changed)
                .sensoryFeedback(.success, trigger: markedDone)
            }
        }
    }

    /// Skip, put back and undo: the change moves the page gently and gives a selection tick.
    private func change(_ body: () -> Void) {
        withAnimation(motion.layout, body)
        changed += 1
    }

    private func markDone() {
        withAnimation(motion.layout) {
            engine.recordCompletion(of: session, minutes: session.minutes, markedByHand: true)
        }
        markedDone += 1
    }

    /// How it should feel, then the short coaching for while you do it, as reading text on the canvas.
    @ViewBuilder private var feelBlock: some View {
        let top = session.steps.filter { $0.kind == .work }.map(\.level).max() ?? 2
        let runWalk = session.name.lowercased().contains("walk")
        let lines = Coaching.sessionLines(sport: session.sport, topLevel: top, isRunWalk: runWalk)
        if session.feel != nil || !lines.isEmpty {
            VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                SectionHeading("How it should feel")
                if let feel = session.feel {
                    Text(feel).font(BLFont.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !lines.isEmpty {
                    Text(lines.joined(separator: " ")).font(BLFont.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// Done or skipped, said plainly under the purpose. Nothing for a session still to do.
    @ViewBuilder private var stateLine: some View {
        switch session.state {
        case .done:
            Label(doneText, systemImage: "checkmark.circle.fill")
                .font(BLFont.headline)
                .foregroundStyle(BL.success)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
        case .skipped:
            VStack(alignment: .leading, spacing: BL.Space.m) {
                Label("Skipped. It is left out of this week's totals.", systemImage: "minus.circle")
                    .font(BLFont.secondary)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if session.engineID != nil {
                    Button("Put it back on the plan") { change { engine.unskip(session) } }
                        .buttonStyle(SecondaryButtonStyle(compact: true))
                }
            }
            .transition(.opacity)
        case .planned:
            EmptyView()
        }
    }

    private var doneText: String {
        let minutes = session.doneMinutes ?? session.minutes
        if session.matchedFromHealth { return "Done. Matched to a workout in Health, \(minutes) min." }
        if session.markedByHand { return "Done. You marked it done, \(minutes) min." }
        return session.endedEarly ? "Done, \(minutes) min. Ended early." : "Done, \(minutes) min."
    }

    /// Where this session sits in the plan, with the phase name explained.
    private var phaseLine: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
            JargonText(term: Demo.phase(for: session).glossaryTerm, font: BLFont.secondary, ink: BL.textSecondary)
            Text(Demo.weekLabel(for: session)).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
            Spacer(minLength: 0)
        }
    }

    /// Distance first for swims, then time, target and an estimated load.
    private var readouts: [Readout] {
        var items: [Readout] = []
        if session.showsDistance, let m = session.totalMeters {
            items.append(Readout(label: "distance", value: "\(m)", unit: "m"))
        }
        items.append(Readout(label: "duration", value: "\(session.minutes)", unit: "min"))
        items.append(Readout(label: session.targetLabel, value: session.headlineTarget?.value ?? "easy", unit: session.headlineTarget?.unit ?? "", estimated: session.targetsEstimated))
        items.append(Readout(label: session.state == .done ? "Training load" : "Planned load", value: "\(session.loadPoints)", unit: "points", term: .load, estimated: session.loadEstimated))
        return items
    }

    enum Row { case single(Int, PlanStep), repeatSet(Int, Int, PlanStep, PlanStep?) }

    /// The highest row number the list prints, so the header always matches the numbering the athlete reads.
    private var numberedStepCount: Int {
        groupedRows.reduce(0) { acc, row in
            switch row {
            case .single: return acc + 1
            case .repeatSet(_, _, _, let rest): return acc + (rest == nil ? 1 : 2)
            }
        }
    }

    /// Collapses repeat groups into one "repeat 8 times" row pair, numbering steps as an athlete reads them.
    private var groupedRows: [Row] {
        var rows: [Row] = []
        var seen = Set<Int>()
        var n = 1
        for step in session.steps {
            if let g = step.group {
                if seen.contains(g) { continue }
                seen.insert(g)
                let members = session.steps.filter { $0.group == g }
                let work = members.first { $0.kind == .work } ?? members[0]
                let rest = members.first { $0.kind == .recovery }
                rows.append(.repeatSet(n, step.repeatCount ?? 1, work, rest))
                n += rest == nil ? 1 : 2
            } else {
                rows.append(.single(n, step))
                n += 1
            }
        }
        return rows
    }
}

private extension View {
    /// A step in the ruled table: the group's side padding and a little air above and below.
    func stepRowPadding() -> some View {
        padding(.horizontal, BL.Space.rowH).padding(.vertical, BL.Space.xs)
    }
}

// MARK: Actions of a planned session

/// The ways to do a planned session, the same on Today and in Session detail: send it to the watch (Apple Watch
/// only), start it on the phone, or mark it done. "Start on phone" is built once and is the primary action unless
/// the watch is: with a watch it turns primary as soon as the session has been sent or the send failed.
struct SessionActions: View {
    var session: Session
    @Binding var playerSession: Session?
    /// False leaves the ways to start out, for a place where they are pinned elsewhere.
    var showsStart = true
    /// False leaves "Mark done" out, for a place that has room for the way to start only.
    var showsMarkDone = true
    /// True in a pinned bar, where Start and Mark done share a row when they fit.
    var inBar = false
    var onMarkDone: () -> Void

    @ObservedObject private var setup = UserSetup.shared
    @ObservedObject private var watch = WatchSender.shared
    @ObservedObject private var engine = EngineAdapter.shared
    @Environment(\.dynamicTypeSize) private var type

    private var key: String { session.engineID ?? session.name }
    /// Only a session that is in the plan can be marked done; a player test has no place in it.
    private var canMarkDone: Bool { showsMarkDone && session.engineID != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            if !showsStart {
                if canMarkDone { markDone(compact: false) }
            } else if setup.canSendToWatch {
                // The confirmation comes from the watch's schedule, never from the tap alone.
                WatchSendControl(key: key, title: "Send to watch", scheduledFor: session.scheduledDate ?? Demo.today) {
                    engine.workoutPlans(for: session)
                }
                row(prominent: watch.state(for: key) != .idle)
            } else {
                // Start takes the width and Mark done sits beside it, so the plate and both ways forward fit
                // the first screen. They stack when the row is too narrow or the text is very large.
                row(prominent: true)
            }
        }
    }

    /// Start takes the width, Mark done hugs its words at the same height. They stack when the row is too narrow.
    /// At the largest text sizes a pinned bar keeps to the way to start, so it never covers the page; Mark done
    /// is in the menu at the top of the screen.
    @ViewBuilder private func row(prominent: Bool) -> some View {
        if type.isAccessibilitySize {
            VStack(spacing: BL.Space.m) {
                start(prominent: prominent)
                if canMarkDone, !inBar { markDone(compact: false) }
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: BL.Space.m) {
                    start(prominent: prominent)
                    if canMarkDone { markDone(compact: true) }
                }
                VStack(spacing: BL.Space.m) {
                    start(prominent: prominent)
                    if canMarkDone { markDone(compact: false) }
                }
            }
        }
    }

    @ViewBuilder private func start(prominent: Bool) -> some View {
        let button = Button { playerSession = session } label: {
            Label("Start on phone", systemImage: "iphone")
        }
        if prominent {
            button.buttonStyle(PrimaryButtonStyle())
        } else {
            button.buttonStyle(SecondaryButtonStyle())
        }
    }

    private func markDone(compact: Bool) -> some View {
        Button("Mark done", action: onMarkDone)
            .buttonStyle(SecondaryButtonStyle(beside: compact))
            .accessibilityHint("Marks this session done at its planned \(session.minutes) minutes")
    }
}
