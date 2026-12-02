import SwiftUI

/// The TriSpike shell: onboarding on first launch, then four tabs, with the player as a full screen cover (design spec section 6).
struct ContentView: View {
    enum Tab: String { case today, week, race, methods }

    @ObservedObject private var setup = UserSetup.shared
    @ObservedObject private var themes = ThemeStore.shared
    @EnvironmentObject private var player: PhonePlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var tab: Tab
    @State private var playerSession: Session?
    @State private var playerSmoke: Bool
    /// Set by -screenOnboarding N. While non nil, onboarding shows even if setup is already done.
    @State private var forcedOnboardingStep: Int?
    /// Set by -screenGlossary <term>. Presented over the Today tab.
    @State private var glossaryTerm: Term?

    init() {
        let launch = LaunchConfig.shared
        _tab = State(initialValue: launch.tab)
        _playerSmoke = State(initialValue: launch.playerSmoke)
        _playerSession = State(initialValue: launch.playerSmoke ? Demo.smokeSession : nil)
        _forcedOnboardingStep = State(initialValue: launch.onboardingStep)
        _glossaryTerm = State(initialValue: launch.glossaryTerm)
        // Navigation bars created from here on carry the theme's title voice.
        BLNavigation.apply()
    }

    private var showOnboarding: Bool {
        forcedOnboardingStep != nil || !setup.data.hasOnboarded
    }

    var body: some View {
        let motion = Motion(reduce: reduceMotion)
        ZStack {
            ZStack {
                if showOnboarding {
                    OnboardingFlow(initialStep: forcedOnboardingStep ?? 0, onFinish: { finishOnboarding() })
                        // Setup leaves quickly so the plan has the stage.
                        .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(motion.quick)))
                } else {
                    mainTabs
                        // The plan arrives: a short rise and a fade, or the fade alone under Reduce Motion.
                        .transition(.asymmetric(
                            insertion: reduceMotion ? .opacity : .offset(y: Motion.rise).combined(with: .opacity),
                            removal: .opacity))
                }
            }
            // Tokens are read when a view is built, so a new theme rebuilds the shell (the selected tab is kept here).
            .id(themes.theme)
            .transition(.opacity)
        }
        .background(BL.background.ignoresSafeArea())
        // A new look fades in over the old one.
        .animation(motion.themeFade, value: themes.theme)
        .animation(motion.moment, value: showOnboarding)
        // Finishing setup is a moment: one success tap as the plan appears.
        .sensoryFeedback(.success, trigger: setup.data.hasOnboarded) { _, done in done }
    }

    private var mainTabs: some View {
        TabView(selection: $tab) {
            TodayView(playerSession: $playerSession)
                .tabItem { Label("Today", systemImage: "calendar.day.timeline.left") }
                .tag(Tab.today)
            WeekView(playerSession: $playerSession)
                .tabItem { Label("Week", systemImage: "calendar") }
                .tag(Tab.week)
            RaceView()
                .tabItem { Label("Race", systemImage: "flag.checkered") }
                .tag(Tab.race)
            MethodsView(playerSession: $playerSession, playerSmoke: $playerSmoke)
                .tabItem { Label("You", systemImage: "person.crop.circle") }
                .tag(Tab.methods)
        }
        .tint(BL.accent)
        .fullScreenCover(item: $playerSession) { s in
            PlayerView(session: s, smoke: playerSmoke)
        }
        .sheet(item: $glossaryTerm) { term in
            GlossarySheet(term: term)
        }
        // A session the phone player ended counts as done, whichever screen started it: its Load joins Fitness and Form.
        // A run stopped in the first minute, or ended without saving, is not a finished session and is left alone.
        .onChange(of: player.lastResult) { _, new in
            guard let r = new, r.recorded, r.seconds >= PhonePlayer.minimumRecordedSeconds, let id = r.engineID else { return }
            EngineAdapter.shared.recordCompletion(engineID: id, minutes: Int((r.seconds / 60).rounded()), endedEarly: !r.completed)
        }
    }

    /// Setup is saved by the flow itself in normal use. Setting it here too makes the gate safe either way.
    private func finishOnboarding() {
        setup.data.hasOnboarded = true
        Demo.startPlan()
        forcedOnboardingStep = nil
        tab = .today
    }

    /// Case insensitive presence check for a flag argument such as -screenPlayer.
    static func hasFlag(_ name: String) -> Bool {
        LaunchArgs.hasFlag(name)
    }
}

// MARK: Launch arguments

/// Reads launch arguments and the matching UserDefaults keys (a `-key value` launch pair registers in UserDefaults).
/// Launch arguments are for screenshots and development. A Release build answers "not set" to every one of them,
/// so nothing in a store build can skip setup, reset it, swap in made up data or run a spike.
enum LaunchArgs {
    #if DEBUG
    static let enabled = true
    #else
    static let enabled = false
    #endif

    /// Case insensitive presence check for a flag such as -screenPlayer.
    static func hasFlag(_ name: String) -> Bool {
        guard enabled else { return false }
        let wanted = name.lowercased()
        return ProcessInfo.processInfo.arguments.contains { $0.lowercased() == wanted }
            || UserDefaults.standard.bool(forKey: String(name.drop(while: { $0 == "-" })))
    }

    /// The value after `-name`, from the launch arguments first and UserDefaults second. Nil when there is none.
    static func value(_ name: String) -> String? {
        guard enabled else { return nil }
        let args = ProcessInfo.processInfo.arguments
        let wanted = name.lowercased()
        var raw: String?
        if let i = args.firstIndex(where: { $0.lowercased() == wanted }), i + 1 < args.count, !args[i + 1].hasPrefix("-") {
            raw = args[i + 1]
        }
        raw = raw ?? UserDefaults.standard.string(forKey: String(name.drop(while: { $0 == "-" })))
        let trimmed = raw?.trimmingCharacters(in: .whitespaces)
        return (trimmed?.isEmpty ?? true) ? nil : trimmed
    }

    /// Lowercase letters and digits only, so "recovery-week", "Recovery Week" and "recoveryWeek" all match.
    static func normalized(_ s: String) -> String {
        s.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}

/// Every screenshot launch argument, read once at process start (a screenshot run must be a cold launch per frame).
/// Creating it also applies the arguments that change saved setup, in this order: -resetSetup, -tracker, -skipOnboarding.
///
///   -screen today|week|race|methods   open that tab (methods is the You tab)
///   -screenPlayer                     open the phone player on today's session (or the first one with intervals)
///   -mutePlayer                       the player stays silent: no voice cues, no notification sound, no audio session.
///                                     Always pass it with -screenPlayer in a screenshot run.
///   -playerReady / -playerPaused / -playerFinish   with -screenPlayer: hold the ready screen, pause right after
///                                     the start, or show the finish panel without running a session.
///   -shotScroll <points>              open a screen already scrolled down by that many points (screens that use
///                                     `.shotScroll()` or `.remembersScroll(_:)` on their root scroll view)
///   -screenDetail                     handled by TodayView
///   -screenOnboarding N               show onboarding at step N (0 based), even if setup is done
///                                     (0 Welcome, 1 Your race, 2 Your week, 3 Where you start, 4 Your devices, 5 Your plan)
///   -screenGlossary <term>            glossary sheet for a Term raw value, over Today
///   -screenConnections                open the Connections screen (You tab)
///   -tracker appleWatch|whoop|oura|garmin|otherWatch|phoneOnly   (a comma list picks several: -tracker appleWatch,oura)
///   -readinessFixture none|calibrating|onTrack|below|stale        made up nights for the simulator
///   -shotDevices <list>               draw the app with these devices for this launch only, without saving them
///                                     (the readiness line needs a device that supplies sleep and heart data)
///   -resetSetup                       clear setup, so onboarding shows
///   -skipOnboarding                   go straight to the tabs. Saves hasOnboarded = true, which is harmless on a test device.
///
/// -screen, -screenPlayer, -screenDetail and -screenGlossary also skip onboarding, so existing screenshot commands keep working.
@MainActor
final class LaunchConfig {
    static let shared = LaunchConfig()

    let tab: ContentView.Tab
    let playerSmoke: Bool
    let onboardingStep: Int?
    let glossaryTerm: Term?

    private init() {
        let setup = UserSetup.shared

        // Tab.
        let tabValue = LaunchArgs.value("-screen")?.lowercased() ?? (LaunchArgs.hasFlag("-screenConnections") ? "methods" : "")
        let requestedTab = ContentView.Tab(rawValue: tabValue)
        tab = requestedTab ?? .today

        // Player.
        playerSmoke = LaunchArgs.hasFlag("-screenPlayer")

        // Onboarding step.
        var step: Int?
        if let v = LaunchArgs.value("-screenOnboarding") {
            step = max(0, Int(v) ?? 0)
        } else if LaunchArgs.hasFlag("-screenOnboarding") {
            step = 0
        }
        onboardingStep = step

        // Glossary term.
        if let v = LaunchArgs.value("-screenGlossary") {
            let wanted = LaunchArgs.normalized(v)
            glossaryTerm = Term.allCases.first { LaunchArgs.normalized($0.rawValue) == wanted }
        } else {
            glossaryTerm = nil
        }

        // Saved setup changes.
        if LaunchArgs.hasFlag("-resetSetup") {
            setup.reset()
            Demo.clearPlanStart()
            EngineAdapter.shared.clearCompletions()
            ReadinessCoordinator.shared.reset()
        }
        if let v = LaunchArgs.value("-tracker") {
            let chosen = Self.devices(fromList: v)
            if !chosen.isEmpty { setup.data.devices = DeviceSelection.normalized(chosen) }
        }
        let skips = LaunchArgs.hasFlag("-skipOnboarding")
            || requestedTab != nil
            || playerSmoke
            || LaunchArgs.hasFlag("-screenDetail")
            || LaunchArgs.hasFlag("-screenConnections")
            || glossaryTerm != nil
        if skips && step == nil && !setup.data.hasOnboarded {
            setup.data.hasOnboarded = true
        }
    }

    /// Devices named in a launch argument. Words are separated by commas or spaces; unknown words are ignored.
    static func devices(fromList list: String) -> Set<DeviceChoice> {
        let words = list.split(whereSeparator: { $0 == "," || $0 == " " }).map { LaunchArgs.normalized(String($0)) }
        return Set(words.compactMap { word in DeviceChoice.allCases.first { LaunchArgs.normalized($0.rawValue) == word } })
    }
}
