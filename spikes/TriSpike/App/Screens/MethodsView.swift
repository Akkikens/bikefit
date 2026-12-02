import SwiftUI
import UIKit

// MARK: Pieces for the settings-shaped screens (You, Connections)

/// A section head inside a real `List`: the same sentence case heading the scroll screens use, sitting on the
/// canvas at the group's edge. `lead` is reading text that belongs to the section and stays out of the box.
struct ListHeading: View {
    var text: String
    var lead: String? = nil
    /// A word to explain, as a link under the lead.
    var term: Term? = nil
    var termLabel: String? = nil

    init(_ text: String, lead: String? = nil, term: Term? = nil, termLabel: String? = nil) {
        self.text = text; self.lead = lead; self.term = term; self.termLabel = termLabel
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            Text(text).font(BLFont.heading).foregroundStyle(BL.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let lead {
                Text(lead).font(BLFont.body).foregroundStyle(BL.textPrimary)
            }
            if let term {
                JargonText(term: term, label: termLabel, font: BLFont.body)
                    .padding(.top, BL.Space.xs)
            }
        }
        .textCase(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, lead == nil ? 0 : BL.Space.m)
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: BL.Space.headingGap, trailing: 0))
    }
}

/// A note under a list section, on the canvas.
struct ListFooter: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).font(BLFont.caption).foregroundStyle(BL.textSecondary)
            .textCase(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: BL.Space.s, leading: 0, bottom: 0, trailing: 0))
    }
}

/// One row of a settings list: a leading glyph, a title with an optional value beside it, optional lines under
/// it, and a mark that says what a tap does. The value drops under the title when the two do not fit on a line.
struct SettingRow: View {
    enum Mark { case chevron, leavesApp, none }

    var symbol: String? = nil
    var title: String
    var value: String? = nil
    var details: [String] = []
    var mark: Mark = .chevron
    var ink: Color = BL.textPrimary
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        HStack(spacing: BL.Space.m) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(ink)
                    .frame(width: glyphWidth)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 2) {
                if type.isAccessibilitySize {
                    titleText
                    valueText
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                            titleText.layoutPriority(1)
                            Spacer(minLength: 0)
                            valueText.lineLimit(1)
                        }
                        VStack(alignment: .leading, spacing: 2) { titleText; valueText }
                    }
                }
                ForEach(details, id: \.self) { line in
                    Text(line).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            switch mark {
            case .chevron: RowChevron()
            case .leavesApp:
                Image(systemName: "arrow.up.right").font(BLFont.caption.weight(.semibold))
                    .foregroundStyle(BL.textSecondary).accessibilityHidden(true)
            case .none: EmptyView()
            }
        }
        .frame(minHeight: 28)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var titleText: some View {
        Text(title).font(BLFont.body).foregroundStyle(ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                .multilineTextAlignment(.leading)
        }
    }
}

extension View {
    /// A real inset grouped list on the canvas, with the app's gutter.
    func settingsList() -> some View {
        self
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(BL.background.ignoresSafeArea())
            // The list keeps the system's own side margins (20 pt on an iPhone, and the safe area where a device
            // has one at the side), so a group and its dividers end on the same edge as the groups on scroll screens.
            .listSectionSpacing(BL.Space.sectionGap)
    }

    /// A row on the group surface with the app's divider colour.
    func settingsRow() -> some View {
        self
            .listRowBackground(BL.surface)
            .listRowSeparatorTint(BL.separator)
    }

    /// A row that is not on the group surface: a tile strip or a full-width button.
    func bareRow() -> some View {
        self
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
    }
}

extension SetupSection: Identifiable {
    var id: Self { self }
}

// MARK: You

/// The fourth tab: your plan's answers, the look, connections, the reading pages, privacy, and the two ways to
/// start over. A settings-shaped screen, so it is a real inset grouped list.
struct MethodsView: View {
    @Binding var playerSession: Session?
    @Binding var playerSmoke: Bool
    @ObservedObject private var setup = UserSetup.shared
    @State private var confirmRedo = false
    @State private var confirmDelete = false
    @State private var editAll = false
    @State private var editing: SetupSection?
    /// Counts confirmed destructive actions, so the warning tap lands with the confirmation.
    @State private var confirmed = 0
    /// Where the list has pushed to. Set by -screenConnections so that screen opens on appear.
    @State private var place: Place? = LaunchArgs.hasFlag("-screenConnections") ? .connections : nil

    private let policyURL = PrivacyLinks.url("TSPrivacyPolicyURL")
    private let supportURL = PrivacyLinks.url("TSSupportURL")

    /// Rows the list can be asked to bring on screen.
    private enum Anchor: Hashable { case appearance, learn, end }

    enum Place: Hashable {
        case connections, glossary, privacy, lab
        case reading(MethodsPage.Topic)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            List {
                planSection
                Section {
                    AppearanceCard(showsHeading: false).bareRow().id(Anchor.appearance)
                } header: {
                    ListHeading("Appearance")
                }
                Section {
                    go(.connections) {
                        SettingRow(symbol: "link", title: "Connections",
                                   details: ["Your devices, what each is used for, and how to change them."])
                    }
                }
                Section {
                    go(.glossary) {
                        SettingRow(symbol: "text.book.closed", title: "Glossary", details: ["Plain meanings for every training word in the app."])
                    }
                    ForEach(MethodsPage.Topic.allCases) { topic in
                        go(.reading(topic)) { SettingRow(symbol: topic.symbol, title: topic.title) }
                    }
                } header: {
                    ListHeading("Learn").id(Anchor.learn)
                }
                Section {
                    go(.privacy) {
                        SettingRow(symbol: "hand.raised", title: "Privacy policy",
                                   details: ["What stays on your phone, and what does not."])
                    }
                    if let supportURL {
                        Link(destination: supportURL) {
                            SettingRow(symbol: "questionmark.circle", title: "Support",
                                       details: ["Help and how to get in touch."], mark: .leavesApp)
                        }
                        .settingsRow()
                    }
                } header: {
                    ListHeading("Privacy and support")
                }
                #if DEBUG
                Section {
                    go(.lab) { SettingRow(symbol: "testtube.2", title: "Lab") }
                } header: {
                    ListHeading("Developer")
                } footer: {
                    ListFooter("Developer diagnostics. Nothing here affects your plan.")
                }
                #endif
                startOverSection
            }
            .settingsList()
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
                ScrollMemory.shared.note("learn", offset: y)
            }
            .task {
                // A new look rebuilds the shell: the list comes back with the looks still on screen. The scroll
                // waits for the navigation bar, so the large title collapses instead of standing over the rows.
                let held = ScrollMemory.shared.take("learn") ?? 0
                guard held > 0 || ShotScroll.requested != nil else { return }
                await ScrollMemory.settle()
                withAnimation(ScrollMemory.glide) {
                    if held > 0 {
                        proxy.scrollTo(Anchor.appearance, anchor: .center)
                    } else if let y = ShotScroll.requested {
                        proxy.scrollTo(y < 800 ? Anchor.learn : Anchor.end, anchor: y < 800 ? .top : .bottom)
                    }
                }
            }
            }
            .bottomEdgeSolid()
            .navigationTitle("You")
            .toolbarTitleDisplayMode(.large)
            .navigationDestination(item: $place) { place in
                switch place {
                case .connections: ConnectionsView()
                case .glossary: GlossaryList()
                case .privacy: PrivacyPolicyView(webURL: policyURL)
                case .reading(let topic): MethodsPage(topic: topic)
                case .lab:
                    #if DEBUG
                    LabView(playerSession: $playerSession, playerSmoke: $playerSmoke)
                    #else
                    EmptyView()
                    #endif
                }
            }
            .sheet(item: $editing) { EditSetupSheet(section: $0) }
            .fullScreenCover(isPresented: $editAll) { EditSetupCover() }
            .sensoryFeedback(.warning, trigger: confirmed)
        }
    }

    /// A row that pushes a screen.
    private func go<Label: View>(_ to: Place, @ViewBuilder label: () -> Label) -> some View {
        Button { place = to } label: { label() }
            .settingsRow()
    }

    // MARK: Your plan

    private var planSection: some View {
        Section {
            edit(.race, SettingRow(symbol: "flag.checkered", title: "Race", value: raceValue, details: raceDetails))
            edit(.week, SettingRow(symbol: "clock", title: "Training time", value: hoursValue, details: [daysDetail]))
            edit(.devices, SettingRow(
                symbol: setup.data.followDevice.symbol, title: "Devices",
                value: setup.data.orderedDevices.map(\.title).joined(separator: ", "),
                details: [setup.canSendToWatch ? "Sessions can go to your watch." : "You follow sessions on your phone."]))
            edit(.numbers, SettingRow(symbol: "speedometer", title: "Effort numbers",
                                      value: setup.data.useEstimates ? "Estimated" : "Your numbers"))
            Button { editAll = true } label: {
                SettingRow(symbol: "slider.horizontal.3", title: "Change all answers")
            }
            .settingsRow()
            .accessibilityHint("Change your race, time or devices. Your completed sessions are kept.")
        } header: {
            ListHeading("Your plan")
        } footer: {
            ListFooter("Change your race, time or devices. Your completed sessions are kept.")
        }
    }

    private func edit(_ section: SetupSection, _ row: SettingRow) -> some View {
        Button { editing = section } label: { row }
            .settingsRow()
            .accessibilityHint("Opens this answer to change it")
    }

    private var distanceTitle: String {
        let choice = setup.data.raceChoice
        return choice == .half ? choice.title : "\(choice.title) triathlon"
    }

    private var raceValue: String {
        if setup.data.noRaceYet { return "No race picked yet" }
        let name = setup.data.raceName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? distanceTitle : name
    }

    private var raceDetails: [String] {
        if setup.data.noRaceYet { return ["You are training without a race date."] }
        var lines: [String] = []
        if !setup.data.raceName.trimmingCharacters(in: .whitespaces).isEmpty { lines.append(distanceTitle) }
        lines.append(setup.data.raceChoice.summary)
        lines.append(raceDateLine)
        return lines
    }

    private var raceDateLine: String {
        let date = setup.data.raceDate
        let text = date.formatted(.dateTime.day().month(.wide).year())
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: date)).day ?? 0
        if days < 0 { return text }
        if days == 0 { return "\(text), race day is today" }
        if days < 14 { return "\(text), \(days) \(days == 1 ? "day" : "days") to go" }
        return "\(text), \(days / 7) weeks to go"
    }

    private var hoursValue: String {
        let h = setup.data.hoursPerWeek
        return "\(h) \(h == 1 ? "hour" : "hours") per week"
    }

    private var daysDetail: String {
        let n = setup.data.trainingDays.count
        return "\(n) training \(n == 1 ? "day" : "days") a week"
    }

    // MARK: Starting over

    private var startOverSection: some View {
        Section {
            Button(role: .destructive) { confirmRedo = true } label: {
                SettingRow(symbol: "arrow.counterclockwise", title: "Redo setup", mark: .none, ink: BL.destructive)
            }
            .settingsRow()
            .accessibilityHint("Clears your answers and your completed sessions, and starts setup again")
            .confirmationDialog("Redo your setup?", isPresented: $confirmRedo, titleVisibility: .visible) {
                Button("Start setup again", role: .destructive) {
                    confirmed += 1
                    setup.reset(); ReadinessCoordinator.shared.reset(); EngineAdapter.shared.clearCompletions()
                    // The old plan's workouts come off the watch, so the new plan does not sit beside them.
                    Task { await WatchSender.shared.removeEverythingFromWatch() }
                }
                Button("Keep my setup", role: .cancel) {}
            } message: {
                Text("This clears your answers and your completed sessions, and walks you through setup again.")
            }
            Button(role: .destructive) { confirmDelete = true } label: {
                SettingRow(symbol: "trash", title: "Delete everything", mark: .none, ink: BL.destructive)
            }
            .settingsRow()
            .id(Anchor.end)
            .accessibilityHint("Erases your plan, setup and history from this phone")
            .confirmationDialog("Delete everything?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete everything", role: .destructive) {
                    confirmed += 1
                    DataEraser.eraseAll()
                }
                Button("Keep my data", role: .cancel) {}
            } message: {
                Text("This erases your setup, plan, completed sessions and settings from this phone, then takes you back to the start. It cannot be undone. Workouts in the Health app are not touched.")
            }
        } footer: {
            ListFooter("Redo setup clears your answers and your completed sessions, and starts setup again. Delete everything erases your plan, setup and history from this phone.")

        }
    }
}

// MARK: Reading pages

/// One reading page under Learn: headings and reading text on the canvas, no boxes. Words with an explanation
/// are underlined and open the glossary.
struct MethodsPage: View {
    enum Topic: String, CaseIterable, Identifiable {
        case effort, adapts, weeks
        var id: String { rawValue }
        var symbol: String {
            switch self {
            case .effort: "gauge.with.needle"
            case .adapts: "arrow.triangle.branch"
            case .weeks: "calendar"
            }
        }
        var title: String {
            switch self {
            case .effort: "How your effort ranges are set"
            case .adapts: "How the plan adapts"
            case .weeks: "How your weeks are laid out"
            }
        }
    }

    var topic: Topic

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                switch topic {
                case .effort: effort
                case .adapts: adapts
                case .weeks: weeks
                }
            }
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.l)
            .padding(.bottom, BL.Space.xl)
            .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .shotScroll()
        .background(BL.background.ignoresSafeArea())
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Effort ranges

    @ViewBuilder private var effort: some View {
        block {
            termHeading(.zone, "Effort ranges, also called zones")
        } text: {
            prose("Each sport gets an easy range, a steady range and a hard range. They come from one short hard test per sport. Until you test, the app starts you on a guess and labels it as one.")
        }
        sportBlock(.swim, "Swim paces", term: .css, label: "Set from your CSS, critical swim speed",
                   text: "Swim 400 m as fast as you can, rest 5 to 10 minutes, then swim 200 m as fast as you can. Your pace per 100 m is the gap between the two times, divided by\u{00A0}2. For example, 6:40 and 3:10 is a gap of 3:30, so your pace is 1:45 per 100 m.")
        sportBlock(.bike, "Bike effort", term: .ftp, label: "Set from your FTP, functional threshold power",
                   text: "Ride 20 minutes as hard as you can keep steady. Your FTP is 95 percent of your average power. For example, 215 w for 20 minutes gives an FTP of 204 w. No power meter? Ranges come from your heart rate in a 30 minute hard test instead.")
        sportBlock(.run, "Run paces", term: .threshold, label: "Set from your threshold pace",
                   text: "Run 30 minutes as hard as you can keep steady. Your average pace, for example 5:00 per km, is your threshold pace. Your average heart rate over the last 20 minutes sets your heart rate ranges.")
    }

    /// A sport block carries the sport's disc beside its heading, like everywhere else in the app.
    private func sportBlock(_ sport: Sport, _ title: String, term: Term, label: String, text: String) -> some View {
        block {
            HStack(spacing: BL.Space.m) {
                SportDisc(sport: sport, size: 28)
                SectionHeading(title)
            }
        } text: {
            JargonText(term: term, label: label, font: BLFont.bodyEmphasis)
            prose(text)
        }
    }

    // MARK: Plan adapts

    @ViewBuilder private var adapts: some View {
        block {
            SectionHeading("Changes to your plan")
        } text: {
            prose("The plan changes by eight written rules. Every change shows a reason line, and you can expand it to read the rule.")
        }
        block {
            termHeading(.load, "Load")
        } text: {
            prose("One number for how much a session asks of your body. It comes from power when you have a power meter, and from time spent in each heart rate range when you do not. The heart rate version is less precise.")
        }
        block {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: BL.Space.xl) {
                    termHeading(.fitness, "Fitness")
                    termHeading(.form, "Form")
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: BL.Space.s) {
                    termHeading(.fitness, "Fitness")
                    termHeading(.form, "Form")
                }
            }
        } text: {
            prose("Fitness is your average daily Load over the last 42 days, counting recent days more. It rises when you train steadily. Form is Fitness minus the same kind of average over just the last 7 days, using yesterday's numbers. Higher Form means you are fresher.")
        }
    }

    // MARK: Weeks

    private var phaseTerms: [Term] { [.base, .build, .peak, .taper, .recoveryWeek, .testWeek] }

    @ViewBuilder private var weeks: some View {
        block {
            SectionHeading("Your plan moves through stages")
        } text: {
            prose("Most of the time you train steadily. A lighter week and a short test week are added along the way. Tap a word to read more.")
        }
        RowGroup {
            ForEach(phaseTerms) { term in
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    JargonText(term: term, font: BLFont.headline)
                    Text(term.short).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    // MARK: Pieces

    /// A heading with its reading text 8 pt under it.
    private func block<Heading: View, Body: View>(
        @ViewBuilder heading: () -> Heading, @ViewBuilder text: () -> Body
    ) -> some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            heading()
            text()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func termHeading(_ term: Term, _ label: String) -> some View {
        JargonText(term: term, label: label, font: BLFont.heading)
            .accessibilityAddTraits(.isHeader)
    }

    private func prose(_ text: String) -> some View {
        Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}


private struct LabGroup: Identifiable {
    var key: String
    var title: String
    var id: String { key }
}

#if DEBUG
/// The spike harness, styled as a settings style diagnostics screen (spec section 6, Lab).
/// Stock grouped List, mono rows, no Profiles and no sport color. Colors come from the BL tokens,
/// so Increase Contrast raises secondary text and separators with no extra work here.
struct LabView: View {
    @Binding var playerSession: Session?
    @Binding var playerSmoke: Bool
    @EnvironmentObject private var log: SpikeLog
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var busy = false
    @State private var expanded: UUID?
    @State private var copied = false

    /// The four groups the spec names. They always show, with "Not run" until a check records a row.
    private let coreGroups: [LabGroup] = [
        LabGroup(key: "capability", title: "WorkoutKit"),
        LabGroup(key: "scheduler", title: "Scheduler"),
        LabGroup(key: "health", title: "HealthKit matching"),
        LabGroup(key: "composition", title: "Codec"),
    ]
    /// Extra logs from the phone player and the app itself. Shown only once they have rows.
    private let extraGroups: [LabGroup] = [
        LabGroup(key: "player", title: "Phone player log"),
        LabGroup(key: "lifecycle", title: "Lifecycle"),
        LabGroup(key: "selftest", title: "Runs"),
    ]

    var body: some View {
        List {
            Section {
                Text("Developer diagnostics. Nothing here affects your plan.")
                    .font(BLFont.secondary)
                    .foregroundStyle(BL.textSecondary)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }

            Section {
                perform("Scheduler: week, horizon, count", "applewatch") { await Probes.schedulerFullRun() }
                perform("Health read back and plan link", "heart.text.square") { await Probes.healthReadBack() }
            } header: {
                labHeader("Needs a paired Apple Watch")
            } footer: {
                Text("Keep the phone unlocked and tap Allow. Then open Workout on the watch and check each session.")
            }
            .listRowBackground(BL.surface)
            .listRowSeparatorTint(BL.separator)

            Section {
                Button { playerSmoke = false; playerSession = .playerTest(PhonePlayer.quickTest, name: "Quick test") } label: {
                    Label("Quick test, 6 x 30 s", systemImage: "timer")
                }
                Button { playerSmoke = false; playerSession = .playerTest(PhonePlayer.specTest, name: "Spec test") } label: {
                    Label("Spec test, 30 min, lock the phone", systemImage: "lock")
                }
            } header: {
                labHeader("Phone player")
            } footer: {
                Text("Start, lock the phone, listen for a cue at every step change, check the lock screen countdown.")
            }
            .listRowBackground(BL.surface)
            .listRowSeparatorTint(BL.separator)

            ForEach(coreGroups) { group in
                resultSection(group.key, group.title, alwaysShow: true)
            }
            ForEach(extraGroups) { group in
                resultSection(group.key, group.title, alwaysShow: false)
            }

            Section {
                Button { copyResults() } label: {
                    Label(copied ? "Copied" : "Copy results", systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(log.entries.isEmpty)
                .opacity(log.entries.isEmpty ? 0.4 : 1)
                .sensoryFeedback(trigger: copied) { _, isCopied in isCopied ? .success : nil }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }

            Section {
                ShareLink(item: log.fileURL) { Label("Share results file", systemImage: "square.and.arrow.up") }
                Button(role: .destructive) { log.clear() } label: { Label("Clear results", systemImage: "trash") }
            }
            .listRowBackground(BL.surface)
            .listRowSeparatorTint(BL.separator)
        }
        .scrollContentBackground(.hidden)
        .background(BL.background.ignoresSafeArea())
        .navigationTitle("Lab")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { runAll() } label: { Label("Run all", systemImage: "arrow.clockwise") }
                    .disabled(busy)
                    .accessibilityHint("Runs the checks that work on any device")
            }
        }
        .disabled(busy)
        .overlay { if busy { ProgressView().controlSize(.large) } }
    }

    // MARK: Actions

    /// Run all: the checks that need no hardware, so they work in the simulator and on any phone.
    private func runAll() {
        run {
            Probes.capabilityMatrix()
            Probes.composition()
            await Probes.schedulerStatus()
        }
    }

    private func run(_ action: @escaping @MainActor () async -> Void) {
        guard !busy else { return }
        busy = true
        Task {
            await action()
            busy = false
        }
    }

    private func perform(_ title: String, _ symbol: String, _ action: @escaping @MainActor () async -> Void) -> some View {
        Button { run(action) } label: { Label(title, systemImage: symbol) }
    }

    private func copyResults() {
        UIPasteboard.general.string = resultsText
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    /// Plain text of every row, one line each, for pasting into a note or a message.
    private var resultsText: String {
        let header = "Lab results, \(Date().formatted(date: .abbreviated, time: .standard)), iOS \(UIDevice.current.systemVersion)"
        let lines = log.entries.map { e -> String in
            let mark = e.pass.map { $0 ? "PASS" : "FAIL" } ?? "INFO"
            return "[\(e.spike)] \(mark) \(e.check): \(e.result)"
        }
        return ([header] + lines).joined(separator: "\n")
    }

    // MARK: Results

    @ViewBuilder
    private func resultSection(_ key: String, _ title: String, alwaysShow: Bool) -> some View {
        let rows = log.entries.filter { $0.spike == key }
        if !rows.isEmpty || alwaysShow {
            Section {
                if rows.isEmpty {
                    Text("Not run")
                        .font(BLFont.labMono)
                        .foregroundStyle(BL.textSecondary)
                        .frame(minHeight: 44, alignment: .leading)
                } else {
                    ForEach(rows) { e in resultRow(e) }
                }
            } header: {
                labHeader(title, trailing: rows.isEmpty ? nil : summary(rows))
            }
            .listRowBackground(BL.surface)
            .listRowSeparatorTint(BL.separator)
        }
    }

    private func labHeader(_ title: String, trailing: String? = nil) -> some View {
        HStack {
            Text(title)
            Spacer()
            if let trailing { Text(trailing).monospacedDigit() }
        }
        .font(BLFont.label)
        .foregroundStyle(BL.textSecondary)
        .textCase(nil)
    }

    private func resultRow(_ e: SpikeEntry) -> some View {
        let isOpen = expanded == e.id
        return Button {
            withAnimation(Motion(reduce: reduceMotion).quick) {
                expanded = isOpen ? nil : e.id
            }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: e.pass == true ? "checkmark.circle.fill" : e.pass == false ? "xmark.circle.fill" : "info.circle")
                    .foregroundStyle(e.pass == true ? BL.success : e.pass == false ? BL.destructive : BL.textSecondary)
                    .accessibilityLabel(e.pass == true ? "pass" : e.pass == false ? "fail" : "info")
                VStack(alignment: .leading, spacing: 2) {
                    Text(e.check).font(BLFont.labMono).foregroundStyle(BL.textPrimary)
                    Text(e.result).font(BLFont.labMono).foregroundStyle(BL.textSecondary)
                        .lineLimit(isOpen ? nil : 2)
                    if isOpen {
                        Text(e.time.formatted(date: .omitted, time: .standard))
                            .font(BLFont.labMono).foregroundStyle(BL.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(isOpen ? "Shows less" : "Shows the full result")
    }

    private func summary(_ rows: [SpikeEntry]) -> String {
        let pass = rows.filter { $0.pass == true }.count
        let fail = rows.filter { $0.pass == false }.count
        return fail > 0 ? "\(pass) pass, \(fail) fail" : (pass > 0 ? "\(pass) pass" : "\(rows.count) info")
    }
}
#endif
