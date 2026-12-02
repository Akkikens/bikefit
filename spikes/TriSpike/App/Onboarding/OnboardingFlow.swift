import SwiftUI
import UIKit

/// First launch setup: a welcome, then five counted steps, each with a plain reason for asking.
/// Reads and writes `UserSetup.shared` live, so quitting mid flow loses nothing.
///
/// Steps: 0 Welcome, 1 Your race, 2 Your week, 3 Where you start, 4 Your devices, 5 Your plan.
/// The safety note is the last block of Your plan. The button reads "Read the safety note" and brings the note
/// on screen until its last line has been shown; only then is it "I understand, start training", the explicit
/// tap that confirms it. Nobody can confirm a note that was never on screen.
///
/// The same steps, from Your race on, also change the answers later without wiping anything (`editing`):
/// completed sessions stay, Back stops at the first question and Cancel puts the old answers back.
struct OnboardingFlow: View {
    var initialStep: Int = 0
    /// True when the athlete is changing answers after setup. Nothing is cleared and the welcome is left out.
    var editing = false
    var onFinish: () -> Void
    /// Editing only: leave without keeping the changes.
    var onCancel: () -> Void = {}

    @ObservedObject private var setup = UserSetup.shared
    @State private var step: Int
    @State private var goingForward = true
    /// True once the end of the safety note has been on screen in this visit to Your plan.
    @State private var safetyShown = false
    /// How far the page has followed a drag from the left edge. Springs back by itself when the finger lifts.
    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.4, dampingFraction: 1))) private var edgePull: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var type

    static let stepCount = 6
    static let stepNames = ["Welcome", "Your race", "Your week", "Where you start", "Your devices", "Your plan"]
    private static let raceStep = 1
    private static let startStep = 3
    private static let lastStep = stepCount - 1
    /// Steps that are counted: everything after the welcome.
    private static let countedSteps = stepCount - raceStep

    /// The first step this run of the flow shows.
    private var firstStep: Int { editing ? Self.raceStep : 0 }
    /// A race date closer than a week cannot carry a plan, so the flow waits for a later date or the no race choice.
    private var raceDateTooClose: Bool {
        step == Self.raceStep && OnboardingRaceStep.dateTooClose(setup.data)
    }
    private var motion: Motion { Motion(reduce: reduceMotion) }

    init(initialStep: Int = 0, editing: Bool = false, onFinish: @escaping () -> Void, onCancel: @escaping () -> Void = {}) {
        self.initialStep = initialStep
        self.editing = editing
        self.onFinish = onFinish
        self.onCancel = onCancel
        _step = State(initialValue: min(max(initialStep, editing ? Self.raceStep : 0), Self.stepCount - 1))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollViewReader { proxy in
                ScrollView {
                    stepContent
                        .padding(.horizontal, BL.Space.gutter)
                        .padding(.bottom, BL.Space.xl)
                        .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
                        .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .shotScroll()
                .onChange(of: showSafety) { _, _ in
                    withAnimation(motion.page) { proxy.scrollTo(OnboardingSafetyStep.endAnchor, anchor: .bottom) }
                    // VoiceOver reads the note, since the page moved without a swipe.
                    UIAccessibility.post(notification: .announcement,
                                         argument: "A note on safety. " + OnboardingSafetyStep.acknowledgement)
                }
            }
            .id(step)
            .transition(motion.pageTransition(forward: goingForward))
            .offset(x: reduceMotion ? 0 : edgePull)
        }
        .background(BL.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .simultaneousGesture(edgeBack)
        .onPreferenceChange(SafetyNoteShownKey.self) { shown in
            if shown, step == Self.lastStep { safetyShown = true }
        }
        .onChange(of: step) { _, _ in
            safetyShown = false
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }

    /// The acknowledgement is only on offer once the safety note has been shown.
    private var needsSafetyRead: Bool { step == Self.lastStep && !editing && !safetyShown }
    /// Counts taps on "Read the safety note"; each one brings the note on screen.
    @State private var showSafety = 0

    // MARK: Steps

    @ViewBuilder private var stepContent: some View {
        switch step {
        case 0: OnboardingWelcomeStep()
        case 1: OnboardingRaceStep(setup: setup)
        case 2: OnboardingAboutYouStep(setup: setup)
        case 3: OnboardingStartStep(setup: setup)
        case 4: OnboardingDevicesStep(setup: setup)
        default: OnboardingPlanStep(setup: setup, editing: editing)
        }
    }

    // MARK: Top bar: back, one progress band, Cancel when editing

    /// "Step 2 of 5, Your week". The welcome is not counted.
    private var progressLabel: String {
        guard step >= Self.raceStep else { return Self.stepNames[0] }
        return "Step \(step - Self.raceStep + 1) of \(Self.countedSteps), \(Self.stepNames[min(step, Self.lastStep)])"
    }

    private var progress: CGFloat {
        CGFloat(max(0, step - Self.raceStep + 1)) / CGFloat(Self.countedSteps)
    }

    private var topBar: some View {
        let canGoBack = step > firstStep
        return HStack(spacing: BL.Space.s) {
            Button { go(to: step - 1) } label: {
                Image(systemName: "chevron.left")
                    .font(BLFont.bodyEmphasis)
                    .foregroundStyle(BL.textPrimary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressScaleStyle(scale: 0.94))
            .accessibilityLabel("Back")
            .opacity(canGoBack ? 1 : 0)
            .disabled(!canGoBack)
            .accessibilityHidden(!canGoBack)

            progressBand
                .opacity(step >= Self.raceStep ? 1 : 0)
                .accessibilityHidden(step < Self.raceStep)

            if editing {
                Button("Cancel") { onCancel() }
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                    .accessibilityHint("Puts your earlier answers back")
            } else {
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
        }
        .padding(.leading, BL.Space.s)
        .padding(.trailing, editing ? BL.Space.gutter : BL.Space.s)
        .animation(motion.quick, value: canGoBack)
    }

    /// One thin band that fills as the steps go by. It moves on its own, apart from the page.
    private var progressBand: some View {
        Capsule()
            .fill(BL.controlFill)
            .frame(height: 4)
            .overlay(alignment: .leading) {
                GeometryReader { geo in
                    Capsule()
                        .fill(BL.accent)
                        .frame(width: max(4, geo.size.width * progress))
                        .animation(motion.quick, value: step)
                }
            }
            .overlay {
                if contrast == .increased { Capsule().strokeBorder(BL.separatorHighContrast, lineWidth: 1) }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(progressLabel)
    }

    // MARK: Bottom bar: the one primary action

    private var bottomBar: some View {
        PinnedActionBar {
            // At the largest text sizes the full result at the end of the page says it; the bar keeps to the button.
            if step == Self.startStep, !type.isAccessibilitySize {
                OnboardingStartStep.ResultLine(point: setup.data.startingPoint)
            }
            if raceDateTooClose {
                OnboardingRaceStep.TooCloseWarning()
            }
            Button(action: primaryAction) {
                Text(primaryTitle).lineLimit(2).multilineTextAlignment(.center)
            }
            .buttonStyle(PrimaryButtonStyle())
            // The race step says why, in the warning line above the button.
            .disabled(raceDateTooClose)
            .opacity(raceDateTooClose ? 0.4 : 1)
            .accessibilityHint(raceDateTooClose ? "Pick a later race date first, or train without a date" : "")
        }
        .animation(motion.layout, value: raceDateTooClose)
        .animation(motion.quick, value: needsSafetyRead)
    }

    private var primaryTitle: String {
        Self.primaryTitle(step: step, editing: editing, safetyShown: safetyShown)
    }

    /// What the one button says. On Your plan in first setup it asks for the safety note to be read first.
    static func primaryTitle(step: Int, editing: Bool, safetyShown: Bool) -> String {
        switch step {
        case 0: return "Get started"
        case lastStep:
            if editing { return "Save changes" }
            return safetyShown ? "I understand, start training" : "Read the safety note"
        default: return "Next"
        }
    }

    /// True when a tap on the button may record the safety acknowledgement: first setup, the last step, and the
    /// note has been on screen.
    static func canAcknowledge(step: Int, editing: Bool, safetyShown: Bool) -> Bool {
        step == lastStep && !editing && safetyShown
    }

    private func primaryAction() {
        switch step {
        case Self.lastStep:
            if !editing {
                guard Self.canAcknowledge(step: step, editing: editing, safetyShown: safetyShown) else {
                    showSafety += 1
                    return
                }
                // The safety note has been shown and sits above this button; the tap is the confirmation.
                setup.data.acknowledged = true
                setup.data.hasOnboarded = true
            }
            onFinish()
        default:
            go(to: step + 1)
        }
    }

    // MARK: Moving between steps

    private func go(to target: Int) {
        let clamped = min(max(target, firstStep), Self.lastStep)
        guard clamped != step else { return }
        let forward = clamped > step
        let page = motion.page
        if forward == goingForward {
            withAnimation(page) { step = clamped }
        } else {
            // The leaving page takes its exit from the last time it was drawn, so the direction has to land first.
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { goingForward = forward }
            Task { @MainActor in
                withAnimation(page) { step = clamped }
            }
        }
    }

    /// A drag that starts at the left edge goes back one step, like the system back swipe. The page follows the
    /// finger a little, and lets go past 80 pt.
    private var edgeBack: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($edgePull) { value, pull, _ in
                guard isEdgeBack(value) else { return }
                pull = min(32, max(0, value.translation.width * 0.3))
            }
            .onEnded { value in
                guard isEdgeBack(value), value.translation.width > 80 else { return }
                go(to: step - 1)
            }
    }

    private func isEdgeBack(_ value: DragGesture.Value) -> Bool {
        step > firstStep
            && value.startLocation.x < 24
            && value.translation.width > abs(value.translation.height)
    }
}

/// Reported by the safety note once its last line is on screen.
struct SafetyNoteShownKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Change the answers after setup, without clearing anything: opens the setup questions from Your race on.
/// Completed sessions and the day the plan started are kept. Cancel puts the earlier answers back.
struct EditSetupCover: View {
    @Environment(\.dismiss) private var dismiss
    @State private var before = UserSetup.shared.data

    var body: some View {
        OnboardingFlow(initialStep: 1, editing: true, onFinish: {
            if UserSetup.shared.data != before {
                // The plan changed, so workouts sent from the old one come off the watch.
                Task { await WatchSender.shared.removeEverythingFromWatch() }
            }
            dismiss()
        }, onCancel: {
            UserSetup.shared.data = before
            dismiss()
        })
        .interactiveDismissDisabled()
    }
}

// MARK: One answer at a time

/// The parts of setup that can be changed on their own.
enum SetupSection: Hashable {
    case race, week, start, devices, numbers

    var title: String {
        switch self {
        case .race: OnboardingFlow.stepNames[1]
        case .week: OnboardingFlow.stepNames[2]
        case .start: OnboardingFlow.stepNames[3]
        case .devices: OnboardingFlow.stepNames[4]
        case .numbers: "Effort numbers"
        }
    }
}

/// One setup step alone in a sheet, for changing a single answer later. Same rules as `EditSetupCover`:
/// nothing is cleared, Cancel puts the earlier answers back, and a changed plan comes off the watch.
struct EditSetupSheet: View {
    private let section: SetupSection
    @ObservedObject private var setup = UserSetup.shared
    @Environment(\.dismiss) private var dismiss
    @State private var before = UserSetup.shared.data

    init(section: SetupSection) { self.section = section }

    private var blocked: Bool { section == .race && OnboardingRaceStep.dateTooClose(setup.data) }

    var body: some View {
        NavigationStack {
            ScrollView {
                content
                    .environment(\.obInSheet, true)
                    .padding(.horizontal, BL.Space.gutter)
                    .padding(.bottom, BL.Space.xl)
                    .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BL.background.ignoresSafeArea())
            .navigationTitle(section.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        setup.data = before
                        dismiss()
                    }
                    .accessibilityHint("Puts your earlier answers back")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if setup.data != before {
                            // The plan changed, so workouts sent from the old one come off the watch.
                            Task { await WatchSender.shared.removeEverythingFromWatch() }
                        }
                        dismiss()
                    }
                    .disabled(blocked)
                }
            }
        }
        .tint(BL.textPrimary)
        .interactiveDismissDisabled()
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .race: OnboardingRaceStep(setup: setup)
        case .week: OnboardingAboutYouStep(setup: setup)
        case .start: OnboardingStartStep(setup: setup)
        case .devices: OnboardingDevicesStep(setup: setup)
        case .numbers: OnboardingNumbersStep(setup: setup).padding(.top, BL.Space.s)
        }
    }
}
