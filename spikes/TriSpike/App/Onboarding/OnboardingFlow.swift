import SwiftUI
import UIKit

/// First launch onboarding: nine short screens, each with a plain reason for asking.
/// Reads and writes `UserSetup.shared` live, so quitting mid flow loses nothing.
///
/// Steps: 0 Welcome, 1 How it works, 2 Safety note, 3 Your race, 4 About you,
/// 5 Where you start, 6 Connect your devices, 7 Your fitness numbers, 8 Your plan.
///
/// The same steps, from Your race on, also change the answers later without wiping anything (`editing`):
/// completed sessions stay, Back stops at the first question and Cancel puts the old answers back.
struct OnboardingFlow: View {
    var initialStep: Int = 0
    /// True when the athlete is changing answers after setup. Nothing is cleared and the welcome steps are left out.
    var editing = false
    var onFinish: () -> Void
    /// Editing only: leave without keeping the changes.
    var onCancel: () -> Void = {}

    @ObservedObject private var setup = UserSetup.shared
    @State private var step: Int
    @State private var goingForward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let stepCount = 9
    private static let safetyStep = 2
    private static let lastStep = stepCount - 1
    private static let raceStep = 3
    private static let numbersStep = 7
    /// The first step this run of the flow shows.
    private var firstStep: Int { editing ? Self.raceStep : 0 }
    /// A race date closer than a week cannot carry a plan, so the flow waits for a later date or the no race choice.
    private var raceDateTooClose: Bool {
        step == Self.raceStep && !setup.data.noRaceYet && OBPlan.weeksUntil(setup.data.raceDate) < 1
    }
    private static let stepNames = ["Welcome", "How it works", "Safety note", "Your race", "Experience and time", "Where you start", "Your devices", "Effort numbers", "Your plan"]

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
            ScrollView {
                stepContent
                    .padding(.horizontal, BL.Space.gutter)
                    .padding(.bottom, BL.Space.xl)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollDismissesKeyboard(.interactively)
            .id(step)
            .transition(.asymmetric(
                insertion: .move(edge: goingForward ? .trailing : .leading).combined(with: .opacity),
                removal: .move(edge: goingForward ? .leading : .trailing).combined(with: .opacity)))
        }
        .background(BL.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .onChange(of: step) { _, _ in
            UIAccessibility.post(notification: .screenChanged, argument: nil)
        }
    }

    // MARK: Steps

    @ViewBuilder private var stepContent: some View {
        switch step {
        case 0: OnboardingWelcomeStep()
        case 1: OnboardingHowItWorksStep()
        case 2: OnboardingSafetyStep(setup: setup)
        case 3: OnboardingRaceStep(setup: setup)
        case 4: OnboardingAboutYouStep(setup: setup)
        case 5: OnboardingStartStep(setup: setup)
        case 6: OnboardingDevicesStep(setup: setup)
        case 7: OnboardingNumbersStep(setup: setup)
        default: OnboardingPlanStep(setup: setup)
        }
    }

    // MARK: Top bar: progress and Skip

    /// "Step 2 of 6, Experience and time": counted from the first step this run shows.
    private var progressLabel: String {
        "Step \(step - firstStep + 1) of \(Self.stepCount - firstStep), \(Self.stepNames[min(step, Self.stepCount - 1)])"
    }

    private var topBar: some View {
        VStack(spacing: BL.Space.xs) {
            HStack(spacing: 4) {
                ForEach(firstStep..<Self.stepCount, id: \.self) { i in
                    Capsule()
                        .fill(i <= step ? BL.accent : BL.textSecondary.opacity(0.3))
                        .frame(height: 4)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(progressLabel)

            HStack {
                Text(progressLabel)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BL.textSecondary)
                    .accessibilityHidden(true)
                Spacer()
                if editing {
                    Button("Cancel") { onCancel() }
                        .font(.body)
                        .contentShape(Rectangle())
                        .foregroundStyle(BL.accent)
                        .frame(minWidth: 44, minHeight: 44)
                        .accessibilityHint("Puts your earlier answers back")
                } else if step == Self.numbersStep && !setup.data.useEstimates {
                    // The one step where Skip differs from Next: it goes back to estimates instead of typed numbers.
                    Button("Skip") {
                        setup.data.useEstimates = true
                        go(to: step + 1)
                    }
                    .font(.body)
                    .contentShape(Rectangle())
                    .foregroundStyle(BL.accent)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityHint("Uses estimates and moves on")
                } else {
                    Color.clear.frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(.horizontal, BL.Space.gutter)
        .padding(.top, BL.Space.s)
    }

    // MARK: Bottom bar: Back and the primary action

    private var bottomBar: some View {
        HStack(spacing: BL.Space.m) {
            if step > firstStep {
                Button { go(to: step - 1) } label: {
                    Text("Back").lineLimit(1).minimumScaleFactor(0.7)
                }
                .buttonStyle(SecondaryButtonStyle())
                .frame(maxWidth: 120)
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
        .padding(.horizontal, BL.Space.gutter)
        .padding(.top, BL.Space.m)
        .padding(.bottom, BL.Space.s)
        .background(BL.background.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) { Divider().overlay(BL.separator) }
    }

    private var primaryTitle: String {
        switch step {
        case 0: return "Get started"
        case Self.safetyStep: return setup.data.acknowledged ? "Next" : "I understand"
        case Self.lastStep:
            if editing { return "Save changes" }
            return setup.data.acknowledged ? "Start training" : "Read the safety note"
        default: return "Next"
        }
    }

    private func primaryAction() {
        switch step {
        case Self.safetyStep:
            setup.data.acknowledged = true
            go(to: step + 1)
        case Self.lastStep:
            if editing {
                onFinish()
            } else if setup.data.acknowledged {
                setup.data.hasOnboarded = true
                onFinish()
            } else {
                go(to: Self.safetyStep)
            }
        default:
            go(to: step + 1)
        }
    }

    private func go(to target: Int) {
        let clamped = min(max(target, firstStep), Self.lastStep)
        guard clamped != step else { return }
        goingForward = clamped > step
        withAnimation(Motion(reduce: reduceMotion).animation(.easeInOut(duration: 0.25))) {
            step = clamped
        }
    }
}

/// Change the answers after setup, without clearing anything: opens the setup questions from Your race on.
/// Completed sessions and the day the plan started are kept. Cancel puts the earlier answers back.
struct EditSetupCover: View {
    @Environment(\.dismiss) private var dismiss
    @State private var before = UserSetup.shared.data

    var body: some View {
        OnboardingFlow(initialStep: 3, editing: true, onFinish: {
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
