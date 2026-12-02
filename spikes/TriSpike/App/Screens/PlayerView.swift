import SwiftUI

/// Full screen phone player (spec section 6): always true black, readable at arm's length on a trainer.
struct PlayerView: View {
    var session: Session
    var smoke = false
    @EnvironmentObject private var player: PhonePlayer
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @ScaledMetric(relativeTo: .largeTitle) private var countSize: CGFloat = 96
    @ScaledMetric(relativeTo: .largeTitle) private var doneSize: CGFloat = 56
    @ScaledMetric(relativeTo: .title) private var targetSize: CGFloat = 34
    @ScaledMetric(relativeTo: .body) private var stripHeight: CGFloat = 48
    @ScaledMetric(relativeTo: .body) private var readyChartHeight: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var finishChartHeight: CGFloat = 72
    /// Room kept for the step name, target, rep line and coaching, so a step change never moves the rows under it.
    @ScaledMetric(relativeTo: .body) private var stepBlockHeight: CGFloat = 118
    @ScaledMetric(relativeTo: .headline) private var statusLine: CGFloat = 24
    @State private var confirmEnd = false
    @State private var started = false
    /// Ready, then the session, then the finish panel.
    private enum Phase: Equatable { case ready, running, finished }
    @State private var phase: Phase = .ready
    @State private var countdown = ReadyCountdown(began: Date())
    @State private var count = ReadyCountdown.length
    /// The result the finish panel opened on, kept in case the player clears its own.
    @State private var finished: PhonePlayer.Result?
    /// True once the athlete closed the ready screen. The cover takes a moment to slide away and the count keeps
    /// running under it, so without this a session could start with no screen to stop it from.
    @State private var leaving = false
    /// The step name and target rise into place once, as the session starts.
    @State private var settled = false
    /// The step a skip button asked for, so that change gives the selection tick, not the step change thump.
    @State private var skipTarget: Int?
    /// The step whose sport band is showing under the top bar, for a moment after a step change.
    @State private var bandStep: Int?
    @State private var destructiveEnds = 0
    /// The finish panel's chart has been inked in and its lines have arrived.
    @State private var inked = false

    private var motion: Motion { Motion(reduce: reduceMotion) }
    private var compact: Bool { typeSize.isAccessibilitySize }
    private var index: Int { min(player.stepIndex, max(0, session.steps.count - 1)) }
    private var current: PlanStep? { session.steps.indices.contains(index) ? session.steps[index] : nil }
    private var next: PlanStep? { session.steps.indices.contains(index + 1) ? session.steps[index + 1] : nil }
    /// Paused dim. textPrimary survives 0.55 on black (5.61:1); textSecondary and sport ink need 0.8 to stay above 4.5:1 (5.03, 7.37, 8.08).
    private var dim: Double { player.isPaused ? 0.55 : 1 }
    private var dimSecondary: Double { player.isPaused ? 0.8 : 1 }
    private var sessionRemaining: TimeInterval { max(0, player.totalSeconds - player.elapsed) }
    private var plannedSeconds: TimeInterval { session.steps.reduce(0) { $0 + $1.seconds } }
    /// A session with a step of an hour or more shows h:mm:ss, so its clock is sized for that from the start.
    private var hasHours: Bool { (session.steps.map(\.seconds).max() ?? 0) >= 3600 }

    var body: some View {
        ZStack {
            switch phase {
            case .ready: ready.transition(.opacity)
            case .running: running.transition(.opacity)
            case .finished: finishPanel.transition(.opacity)
            }
        }
        .background(BL.playerBackground.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sensoryFeedback(.impact(weight: .heavy), trigger: started) { _, now in now }
        .sensoryFeedback(.success, trigger: phase) { _, now in
            now == .finished && finished.map { PlayerSummary($0).outcome != .notRecorded } == true
        }
        .onChange(of: player.isRunning) { _, isRunning in
            guard !isRunning, started else { return }
            // An unattended smoke run closes itself, as it always has.
            if smoke { dismiss(); return }
            finished = player.lastResult
            withAnimation(motion.themeFade) { phase = .finished }
        }
        .task {
            // Screenshot runs only: hold the ready screen, or show the finish panel, without starting anything.
            if smoke, LaunchArgs.hasFlag("-playerFinish") {
                finished = PhonePlayer.Result(name: session.name, seconds: plannedSeconds, completed: true,
                                              plannedSeconds: plannedSeconds, stepCount: session.steps.count,
                                              stepsReached: session.steps.count)
                phase = .finished
                return
            }
            if smoke, LaunchArgs.hasFlag("-playerReady") { return }
            // A smoke run starts at once. So does a session that is somehow already going.
            if smoke || player.isRunning {
                await begin()
                if smoke, LaunchArgs.hasFlag("-playerPaused") { player.pause() }
                return
            }
            // With VoiceOver on nothing starts by itself: the athlete presses Start when ready.
            guard !voiceOver else { return }
            // The count starts once the cover has settled, so the first number is not spent on the slide up.
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }
            countdown = ReadyCountdown(began: Date())
            count = countdown.remaining(at: Date())
            while ReadyGate.keepsCounting(started: started, leaving: leaving), !countdown.isDue(at: Date()) {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
                count = countdown.remaining(at: Date())
            }
            await begin()
        }
    }

    /// Closes the ready screen without starting anything.
    private func leave() {
        leaving = true
        dismiss()
    }

    /// Starts the session once, from the countdown or the Start now button.
    private func begin() async {
        guard ReadyGate.mayStart(started: started, leaving: leaving) else { return }
        started = true
        withAnimation(motion.themeFade) { phase = .running }
        await player.start(name: session.name,
                           sport: session.sport,
                           steps: session.steps.enumerated().map { i, s in
                               PhonePlayer.Step(name: s.name, seconds: s.seconds, target: s.target, sport: s.sport, cue: cue(at: i))
                           },
                           engineID: session.engineID,
                           smoke: smoke)
    }

    // MARK: Ready

    /// Before the clock runs: what is about to start, a short count, and one way out that starts nothing.
    private var ready: some View {
        VStack(spacing: 0) {
            FitsOrScrolls { readyContent }
            VStack(spacing: BL.Space.s) {
                Button(voiceOver ? "Start" : "Start now") { Task { await begin() } }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Not now") { leave() }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityHint("Closes the player without starting the session")
            }
            .padding(.horizontal, BL.Space.gutter)
            .padding(.bottom, BL.Space.m)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: count)
    }

    private var readyContent: some View {
        VStack(spacing: BL.Space.xl) {
            VStack(spacing: BL.Space.s) {
                Text(session.name)
                    .font(BLFont.title)
                    .foregroundStyle(BL.Player.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Label {
                    Text("\(session.chipWord), \(session.steps.count) \(session.steps.count == 1 ? "step" : "steps"), \(duration(player.isRunning ? player.totalSeconds : plannedSeconds))")
                } icon: {
                    Image(systemName: session.sport.symbol()).fontWeight(.semibold)
                }
                .font(BLFont.secondary)
                .foregroundStyle(BL.Player.textSecondary)
                .multilineTextAlignment(.center)
            }
            .padding(.top, BL.Space.l)

            if voiceOver {
                Text("Ready when you are")
                    .font(BLFont.heading)
                    .foregroundStyle(BL.Player.textPrimary)
                    .padding(.vertical, BL.Space.xl)
            } else {
                VStack(spacing: 0) {
                    Text("Starting in")
                        .font(BLFont.label)
                        .foregroundStyle(BL.Player.textSecondary)
                        .accessibilityHidden(true)
                    Text("\(max(1, count))")
                        .font(BLFont.display(min(countSize, 140)))
                        .tracking(BLFont.displayTracking)
                        .foregroundStyle(BL.Player.textPrimary)
                        .contentTransition(reduceMotion ? .opacity : .numericText(countsDown: true))
                        .animation(motion.quick, value: count)
                        .accessibilityLabel("Starting in \(max(1, count)) seconds")
                }
            }

            if let first = session.steps.first {
                VStack(spacing: BL.Space.m) {
                    ProfileView(steps: session.steps, mode: .structure, height: compact ? 48 : readyChartHeight,
                                ruler: false, onBlack: true)
                    VStack(spacing: BL.Space.xs) {
                        Text("First: \(first.name), \(duration(first.seconds))")
                            .font(BLFont.heading)
                            .foregroundStyle(BL.Player.textPrimary)
                        if let target = first.target {
                            Text(target)
                                .font(BLFont.secondary)
                                .foregroundStyle(BL.Player.textSecondary)
                        }
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, BL.Space.gutter)
        .padding(.bottom, BL.Space.l)
    }

    // MARK: Finish

    /// After the session: its chart inked in as far as it was done, what was done in words, and one button home.
    private var finishPanel: some View {
        // The player's own copy is live, so the Health line moves from saving to saved while the panel is open.
        let live = player.lastResult.flatMap { $0.startedAt == finished?.startedAt ? $0 : nil }
        let result = live ?? finished ?? PhonePlayer.Result(name: session.name, seconds: 0, completed: false, recorded: false)
        let summary = PlayerSummary(result)
        // The chart is inked only as far as the athlete went: all of it for a finished session, none when nothing counted.
        let share: CGFloat = switch summary.outcome {
        case .finished: 1
        case .endedEarly: plannedSeconds > 0 ? CGFloat(min(1, result.seconds / plannedSeconds)) : 0
        case .notRecorded: 0
        }
        return VStack(spacing: 0) {
            FitsOrScrolls {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        ProfileView(steps: session.steps, mode: .state(.planned), height: finishChartHeight, ruler: false, onBlack: true)
                            .opacity(0.5)
                        ProfileView(steps: session.steps, mode: .state(.done), height: finishChartHeight, ruler: false, onBlack: true)
                            .mask(alignment: .leading) {
                                Rectangle().scaleEffect(x: reduceMotion || inked ? share : 0, anchor: .leading)
                            }
                            .animation(motion.draw, value: inked)
                    }
                    .opacity(reduceMotion && !inked ? 0 : 1)
                    .animation(motion.draw, value: inked)
                    .accessibilityHidden(true)
                    .padding(.top, BL.Space.l)

                    VStack(alignment: .leading, spacing: BL.Space.xs) {
                        Text(summary.title)
                            .font(BLFont.title)
                            .foregroundStyle(BL.Player.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Text(session.name)
                            .font(BLFont.secondary)
                            .foregroundStyle(BL.Player.textSecondary)
                    }
                    .padding(.top, BL.Space.xl)
                    .modifier(Arrival(beat: 0, shown: inked))

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                            Text(summary.doneValue)
                                .font(BLFont.display(min(doneSize, 96)))
                                .tracking(BLFont.displayTracking)
                                .foregroundStyle(BL.Player.textPrimary)
                                .lineLimit(1).minimumScaleFactor(0.5)
                            Text(summary.doneUnit).font(BLFont.heading).foregroundStyle(BL.Player.textSecondary)
                        }
                        Text("done of \(summary.plannedMinutes) min planned")
                            .font(BLFont.label)
                            .foregroundStyle(BL.Player.textSecondary)
                    }
                    .padding(.top, BL.Space.xl)
                    .modifier(Arrival(beat: 1, shown: inked))

                    Text(summary.detail)
                        .font(BLFont.body)
                        .foregroundStyle(BL.Player.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, BL.Space.xl)
                        .modifier(Arrival(beat: 2, shown: inked))

                    VStack(alignment: .leading, spacing: BL.Space.xs) {
                        if let line = summary.healthLine { Text(line) }
                        if let line = summary.planLine { Text(line) }
                    }
                    .font(BLFont.body)
                    .foregroundStyle(BL.Player.textSecondary)
                    .padding(.top, BL.Space.s)
                    .modifier(Arrival(beat: 3, shown: inked))
                }
                .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, BL.Space.gutter)
                .padding(.bottom, BL.Space.l)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(summary.spoken)
            }
            Button("Done") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, BL.Space.gutter)
                .padding(.bottom, BL.Space.m)
        }
        .onAppear { inked = true }
    }

    /// One beat of the finish panel arriving: a short rise and a fade, a little after the beat before it.
    private struct Arrival: ViewModifier {
        var beat: Int
        var shown: Bool
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        func body(content: Content) -> some View {
            let delay = reduceMotion ? 0 : Motion.stagger[min(beat, Motion.stagger.count - 1)]
            content
                .opacity(shown ? 1 : 0)
                .offset(y: shown || reduceMotion ? 0 : Motion.rise)
                .animation(Motion(reduce: reduceMotion).moment.delay(delay), value: shown)
        }
    }

    // MARK: Session

    private var running: some View {
        GeometryReader { geo in
            // The clock is sized once from the width and never changes during a session.
            let clockSize = BLFont.clockSize(width: geo.size.width - BL.Space.gutter * 2, hours: hasHours)
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                VStack(spacing: 0) {
                    topBar.opacity(dimSecondary)
                        .padding(.horizontal, BL.Space.gutter)
                    stepBand
                    // The three tiers share the height when they fit, and scroll at the largest text sizes.
                    ViewThatFits(in: .vertical) {
                        tiers(clockSize: clockSize, spread: true)
                        ScrollView { tiers(clockSize: clockSize, spread: false) }
                    }
                    .animation(motion.quick, value: player.isPaused)
                    controls
                        .padding(.horizontal, BL.Space.gutter)
                        .padding(.bottom, BL.Space.m)
                }
            }
        }
        .onAppear {
            guard !settled else { return }
            withAnimation(motion.page) { settled = true }
        }
        .sensoryFeedback(trigger: player.stepIndex) { _, now in
            now == skipTarget ? .selection : .impact(weight: .medium)
        }
        .sensoryFeedback(trigger: player.isPaused) { _, paused in
            paused ? .impact(flexibility: .rigid) : .impact(flexibility: .soft)
        }
        .sensoryFeedback(.warning, trigger: destructiveEnds)
        .onChange(of: player.stepIndex) { old, i in
            showBand(for: i, from: old)
            // Voice cues already speak the step; only announce when they are off so VoiceOver users hear it once.
            guard !player.voiceOn else { return }
            if session.steps.indices.contains(i) {
                let step = session.steps[i]
                let place = cue(at: i) ?? "\(step.name), step \(i + 1) of \(session.steps.count)"
                let target = step.target.map { ", \($0)" } ?? ""
                AccessibilityNotification.Announcement("\(place), \(duration(step.seconds))\(target)").post()
            } else if i >= session.steps.count {
                AccessibilityNotification.Announcement("Session complete").post()
            }
        }
        .confirmationDialog("End this session?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("End and save") { Task { await player.stop(save: !player.smoke) } }
            Button("End without saving", role: .destructive) {
                destructiveEnds += 1
                Task { await player.stop(save: false) }
            }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("A session stopped in its first minute is never saved.")
        }
    }

    private func tiers(clockSize: CGFloat, spread: Bool) -> some View {
        VStack(spacing: 0) {
            if spread { Spacer(minLength: 0) }
            clockTier(size: clockSize)
            if spread { Spacer(minLength: BL.Space.m) } else { Spacer().frame(height: BL.Space.xl) }
            stepTier
            if spread { Spacer(minLength: BL.Space.m) } else { Spacer().frame(height: BL.Space.xl) }
            lowerTier
        }
        .padding(.horizontal, BL.Space.gutter)
        .padding(.bottom, BL.Space.m)
    }

    /// A band in the new step's sport colour marks a step change for a moment, then fades. Not under Reduce Motion.
    private func showBand(for i: Int, from old: Int) {
        guard !reduceMotion, old != i, session.steps.indices.contains(i) else { return }
        bandStep = i
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard bandStep == i else { return }
            withAnimation(motion.quick) { bandStep = nil }
        }
    }

    private var stepBand: some View {
        Rectangle()
            .fill((bandStep.flatMap { session.steps.indices.contains($0) ? session.steps[$0] : nil } ?? current)?.sport.plateFill ?? .clear)
            .frame(height: 6)
            .opacity(bandStep == nil ? 0 : 1)
            .accessibilityHidden(true)
    }

    private var topBar: some View {
        HStack(spacing: BL.Space.s) {
            Button("End") { confirmEnd = true }
                .font(BLFont.bodyEmphasis)
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityLabel("End session")
            Spacer(minLength: 0)
            Label {
                Text(session.name).lineLimit(1)
            } icon: {
                Image(systemName: (current?.sport ?? session.sport).symbol()).fontWeight(.semibold)
            }
            .font(BLFont.secondary)
            .foregroundStyle(BL.Player.textSecondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(session.brickSecond.map { "Brick, \(session.sport.word) then \($0.word), \(session.name)" }
                                ?? "\(session.sport.word), \(session.name)")
            Spacer(minLength: 0)
            Button { player.voiceOn.toggle() } label: {
                Image(systemName: player.voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(BLFont.bodyEmphasis)
                    .frame(width: 44, height: 44, alignment: .trailing)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .accessibilityLabel(player.voiceOn ? "Voice cues on" : "Voice cues off")
        }
        .foregroundStyle(BL.Player.textPrimary)
        .buttonStyle(PressScaleStyle())
    }

    // Tier 1: the time left in this step, as large as the width allows.
    private func clockTier(size: CGFloat) -> some View {
        let lastSeconds = !player.isPaused && player.isRunning && player.stepRemaining <= 5
        return VStack(spacing: 0) {
            Text(clock(player.stepRemaining))
                .font(BLFont.clock(size))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(lastSeconds ? BL.Player.accent : BL.Player.textPrimary)
                // The face carries empty room above and below its digits; the tier keeps only the digits' own height.
                .padding(.top, -size * 0.12)
                .padding(.bottom, -size * 0.1)
                .transaction { $0.animation = nil }
                .accessibilityLabel("Time left in step")
                .accessibilityValue(spokenRemaining)
                .accessibilityAddTraits(.updatesFrequently)
            // One line that is always there: what the clock counts, or that it has stopped.
            ZStack {
                Text("left in this step")
                    .foregroundStyle(BL.Player.textSecondary)
                    .opacity(player.isPaused ? 0 : 1)
                Text("Paused")
                    .font(BLFont.headline)
                    .foregroundStyle(BL.Player.accent)
                    .opacity(player.isPaused ? 1 : 0)
            }
            .font(BLFont.label)
            .frame(minHeight: statusLine)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }

    // Tier 2: what to do now. It crossfades on a step change inside a fixed space.
    private var stepTier: some View {
        ZStack(alignment: .top) {
            if let c = current {
                VStack(spacing: BL.Space.s) {
                    Text(c.name)
                        .font(BLFont.title)
                        .foregroundStyle(BL.Player.textPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(dim)
                        .accessibilityHint(c.coaching)
                    if let t = c.target {
                        PlayerTarget(raw: t, ink: c.sport.playerInk, size: min(targetSize, 56))
                            .opacity(dimSecondary)
                    }
                    if let rep = repLabel(at: index) {
                        Text(rep)
                            .font(BLFont.heading)
                            .monospacedDigit()
                            .foregroundStyle(BL.Player.textPrimary)
                            .opacity(dim)
                    }
                    // The coaching line is for the start of a step; it then leaves its space empty so nothing moves.
                    let fresh = c.seconds - player.stepRemaining < 8
                    Text(c.coaching)
                        .font(BLFont.secondary)
                        .foregroundStyle(BL.Player.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .opacity(fresh ? dimSecondary : 0)
                        .animation(motion.quick, value: fresh)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity)
                .id(index)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, minHeight: stepBlockHeight, alignment: .top)
        .offset(y: settled || reduceMotion ? 0 : 8)
        .animation(motion.page, value: index)
    }

    // Tier 3: what comes next, and where this is in the session.
    private var lowerTier: some View {
        VStack(spacing: BL.Space.m) {
            nextRow
            VStack(spacing: BL.Space.xs) {
                ProfileView(steps: session.steps, mode: .player(progress: player.elapsed),
                            height: min(stripHeight, 72), ruler: false, onBlack: true)
                    .transaction { $0.animation = nil }
                HStack(alignment: .firstTextBaseline) {
                    Text("Step \(index + 1) of \(session.steps.count)")
                    Spacer(minLength: BL.Space.s)
                    Text("\(duration(sessionRemaining)) left")
                }
                .font(BLFont.caption)
                .monospacedDigit()
                .foregroundStyle(BL.Player.textSecondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(placeText), \(spokenSessionLeft) left in the session")
            }
        }
        .opacity(dimSecondary)
    }

    /// Where the athlete is: the rep inside a set when there is one, otherwise the step count.
    private var placeText: String {
        repLabel(at: index) ?? "Step \(index + 1) of \(session.steps.count)"
    }

    @ViewBuilder private var nextRow: some View {
        if let n = next {
            let name = cue(at: index + 1) ?? n.name
            // A step named "Steady hard run, 15 min" already says its length.
            let showDuration = !n.name.contains(duration(n.seconds))
            let detail = [showDuration ? duration(n.seconds) : nil, n.target].compactMap { $0 }.joined(separator: ", ")
            // "Next" has its own column, so a name that wraps lines up under itself, not under the word Next.
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                Text("Next")
                    .font(BLFont.secondary)
                    .foregroundStyle(BL.Player.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(BLFont.headline).foregroundStyle(BL.Player.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !detail.isEmpty {
                        Text(detail).font(BLFont.secondary).monospacedDigit().foregroundStyle(BL.Player.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(["Next", name, duration(n.seconds), n.target].compactMap { $0 }.joined(separator: ", "))
        } else {
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                Text("Next").font(BLFont.secondary).foregroundStyle(BL.Player.textSecondary).accessibilityHidden(true)
                Text("Last step").font(BLFont.headline).foregroundStyle(BL.Player.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private let controlHeight: CGFloat = 104

    /// One large pause button, with the two skips out at the edges where a thumb does not find them by accident.
    private var controls: some View {
        HStack(spacing: 0) {
            skipButton(symbol: "backward.end.fill", label: "Previous step", delta: -1, enabled: index > 0)
            Spacer(minLength: 40)
            Button {
                if player.isPaused { Task { await player.resume() } } else { player.pause() }
            } label: {
                Image(systemName: player.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(BL.Player.onAccent)
                    .frame(width: 88, height: 88)
                    .background(BL.Player.accent, in: Circle())
                    .contentShape(Circle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressScaleStyle(scale: 0.92))
            .accessibilityLabel(player.isPaused ? "Resume" : "Pause")
            Spacer(minLength: 40)
            skipButton(symbol: "forward.end.fill", label: "Next step", delta: 1, enabled: next != nil)
        }
        .padding(.horizontal, BL.Space.m)
        .frame(maxWidth: .infinity, minHeight: controlHeight)
        .modifier(PlateBackground())
    }

    private func skipButton(symbol: String, label: String, delta: Int, enabled: Bool) -> some View {
        Button {
            skipTarget = player.stepIndex + delta
            Task { await player.skip(by: delta) }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(enabled ? BL.Player.textPrimary : BL.Player.textSecondary.opacity(0.5))
                .frame(width: 56, height: 56)
                .background(BL.plateRaised, in: Circle())
                .contentShape(Circle())
                .animation(motion.quick, value: enabled)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(label)
        .disabled(!enabled)
    }

    // MARK: Rep context

    /// Rep context for a step inside a repeat set, the way an athlete counts it.
    private struct Rep { var number: Int; var total: Int; var isRest: Bool }

    private func rep(at i: Int) -> Rep? {
        let steps = session.steps
        guard steps.indices.contains(i), let g = steps[i].group else { return nil }
        let works = steps.indices.filter { steps[$0].group == g && steps[$0].kind == .work }
        guard let first = works.first else { return nil }
        let total = steps[first].repeatCount ?? works.count
        let done = works.filter { $0 < i }.count
        if steps[i].kind == .work { return Rep(number: done + 1, total: total, isRest: false) }
        return done < total ? Rep(number: done + 1, total: total, isRest: true) : nil
    }

    /// Display line: "Rep 3 of 8", or "Rest, then rep 4 of 8" between reps. Nil outside a set.
    private func repLabel(at i: Int) -> String? {
        guard let r = rep(at: i) else { return nil }
        return r.isRest ? "Rest, then rep \(r.number) of \(r.total)" : "Rep \(r.number) of \(r.total)"
    }

    /// Phrase for voice, notifications and announcements: "Threshold, rep 2 of 2", "Rest, then rep 4 of 8". Nil outside a set.
    private func cue(at i: Int) -> String? {
        guard let r = rep(at: i), session.steps.indices.contains(i) else { return nil }
        let name = session.steps[i].name
        return r.isRest ? "\(name), then rep \(r.number) of \(r.total)" : "\(name), rep \(r.number) of \(r.total)"
    }

    // MARK: Formatting

    private func clock(_ s: TimeInterval) -> String {
        let total = Int(s.rounded(.up))
        return total >= 3600 ? String(format: "%d:%02d:%02d", total / 3600, total % 3600 / 60, total % 60)
                             : String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Same rounding as the numeral, so the spoken value matches what is on screen.
    private var spokenRemaining: String {
        let seconds = Int(player.stepRemaining.rounded(.up))
        let spoken = Duration.seconds(seconds)
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .wide))
        return player.isPaused ? "\(spoken), paused" : spoken
    }

    private var spokenSessionLeft: String {
        let minutes = Int((sessionRemaining / 60).rounded(.up))
        guard minutes > 0 else { return "less than a minute" }
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}

/// Content that sits in the middle of the room it has, and scrolls when the text is too large to fit.
private struct FitsOrScrolls<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                content
                Spacer(minLength: 0)
            }
            ScrollView { content }
        }
    }
}

/// A step target at arm's length: the number large, its unit smaller beside it. "easy" and other words stay one size.
private struct PlayerTarget: View {
    var raw: String
    var ink: Color
    var size: CGFloat

    /// Longest first, so " per 100 m" is matched before " m".
    private static let units = [" per 100 m", " per km", " watts", " min", " km", " m", " s"]

    private var split: (value: String, unit: String)? {
        for u in Self.units where raw.hasSuffix(u) {
            let value = String(raw.dropLast(u.count))
            guard let last = value.last, last.isNumber else { continue }
            return (value, String(u.dropFirst()))
        }
        return nil
    }

    private var spoken: String {
        raw.replacingOccurrences(of: " per 100 m", with: " per 100 meters")
            .replacingOccurrences(of: " per km", with: " per kilometer")
    }

    var body: some View {
        let big = Font.system(size: size, weight: .semibold).monospacedDigit()
        Group {
            if let s = split {
                Text("\(Text(s.value).font(big)) \(Text(s.unit).font(.system(size: size * 0.6, weight: .semibold)))")
            } else {
                Text(raw).font(big)
            }
        }
        .foregroundStyle(ink)
        .multilineTextAlignment(.center)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
        .accessibilityLabel(spoken)
    }
}

/// Liquid Glass on iOS 26, solid elevated surface on iOS 18.
private struct PlateBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular, in: RoundedRectangle(cornerRadius: BL.Radius.plate, style: .continuous))
        } else {
            content.background(BL.Player.plate, in: RoundedRectangle(cornerRadius: BL.Radius.plate, style: .continuous))
        }
    }
}

extension Session {
    /// Player test sessions for the Lab: same steps as the spike's quick and spec tests.
    static func playerTest(_ steps: [PhonePlayer.Step], name: String) -> Session {
        Session(sport: .run, name: name, purpose: "Player test.",
                steps: steps.enumerated().map { i, s in
                    PlanStep(sport: .run, kind: s.name.lowercased().contains("easy") || s.name.lowercased().contains("cool") ? .recovery : (i == 0 ? .warm : .work),
                             name: s.name, seconds: s.seconds,
                             level: s.name.lowercased().contains("easy") ? 1 : (s.name.lowercased().contains("warm") || s.name.lowercased().contains("cool") ? 2 : 4),
                             target: nil)
                },
                watchLine: "Phone only.")
    }
}
