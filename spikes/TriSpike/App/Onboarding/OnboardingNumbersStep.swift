import SwiftUI
import UIKit

/// The three numbers TriSpike uses to set effort, as the content of a sheet. Estimates by default, with a way
/// to enter your own for people who know theirs. Opened from Your plan and from the You tab.
struct OnboardingNumbersStep: View {
    @ObservedObject var setup: UserSetup

    @State private var bikeText = ""
    @State private var loaded = false
    /// The pace row whose wheels are open. One at a time, like the date rows in Calendar.
    @State private var open: Pace?
    @State private var showTests = false
    @FocusState private var wattsFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Pace { case swim, run }

    private static let swimRange: ClosedRange<Double> = 50...240    // seconds per 100 m
    private static let runRange: ClosedRange<Double> = 150...600    // seconds per km
    /// Where the wheels start when a pace is entered for the first time.
    private static let swimStart: Double = 105
    private static let runStart: Double = 330

    private var motion: Motion { Motion(reduce: reduceMotion) }
    /// Controls under a row line up with its text, past the sport disc.
    @ScaledMetric(relativeTo: .body) private var discScale: CGFloat = 1
    /// The watts box grows with the text, so three digits never clip.
    @ScaledMetric(relativeTo: .body) private var wattsWidth: CGFloat = 96
    private var textInset: CGFloat { 28 * min(discScale, 1.6) + BL.Space.m }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                Text("How hard should training feel?")
                    .font(BLFont.title)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("TriSpike sets your paces from three short tests. You can start with estimates and test later.")
                    .font(BLFont.body)
                    .foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                RowGroup {
                    OBToggleRow(title: "Use estimates for now (recommended)",
                                detail: "We will schedule the tests in your first weeks.",
                                isOn: $setup.data.useEstimates)
                }
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    OBNote(setup.data.useEstimates
                           ? "Already know your numbers? Turn off the switch above to enter them."
                           : "Leave any one without a number and that one stays an estimate.")
                    JargonText(term: .estimated, label: "What is an estimate?", font: BLFont.caption, ink: BL.textSecondary)
                }
                .padding(.horizontal, BL.Space.rowH)
            }

            if setup.data.useEstimates {
                estimates
            } else {
                RowGroup {
                    paceRow(.swim, sport: .swim, term: .css, label: "Swim speed (CSS)",
                            detail: "Your steady hard pace for every 100 m. Found with a 400 m swim and a 200 m swim.",
                            unit: "per 100 m")
                    bikeRow
                    paceRow(.run, sport: .run, term: .threshold, label: "Run pace (threshold)",
                            detail: "A hard but steady pace you could hold for about an hour. Found with a 30 minute hard run.",
                            unit: "per km")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(motion.layout, value: setup.data.useEstimates)
        .animation(motion.layout, value: open)
        .onAppear(perform: loadOnce)
        // The number pad has no return key, so the keyboard gets its own way out.
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { wattsFocused = false }
            }
        }
        .onChange(of: bikeText) { _, text in
            setup.data.ftpWatts = OBFormat.parseWatts(text)
        }
    }

    // MARK: Estimates summary

    /// With estimates on there is nothing to enter, so the three tests sit behind one disclosure.
    private var estimates: some View {
        VStack(alignment: .leading, spacing: BL.Space.s) {
            Text("Your swim, bike and run start on estimated paces. Short tests in your first weeks replace them with your own numbers.")
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            DisclosureGroup(isExpanded: $showTests) {
                VStack(alignment: .leading, spacing: BL.Space.l) {
                    testSummary(.swim, term: .css, label: "Swim speed (CSS)",
                                text: "Swim 400 m as fast as you can, rest 5 to 10 minutes, then swim 200 m as fast as you can.")
                    testSummary(.bike, term: .ftp, label: "Bike power (FTP)",
                                text: setup.data.hasPowerMeter
                                    ? "Ride 20 minutes as hard as you can keep steady."
                                    : "Needs a power meter. You said you do not have one, so bike sessions use how hard it feels.")
                    testSummary(.run, term: .threshold, label: "Run pace (threshold)",
                                text: "Run 30 minutes as hard as you can keep steady.")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, BL.Space.s)
            } label: {
                Text("See the three tests")
                    .font(BLFont.bodyEmphasis)
                    .foregroundStyle(BL.textPrimary)
                    .frame(minHeight: 44, alignment: .leading)
            }
            .tint(BL.textPrimary)
        }
    }

    private func testSummary(_ sport: Sport, term: Term, label: String, text: String) -> some View {
        HStack(alignment: .top, spacing: BL.Space.m) {
            SportDisc(sport: sport, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                JargonText(term: term, label: label, font: BLFont.bodyEmphasis)
                Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Rows

    private func heading(sport: Sport, term: Term, label: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: BL.Space.m) {
            SportDisc(sport: sport, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                JargonText(term: term, label: label, font: BLFont.bodyEmphasis)
                Text(detail)
                    .font(BLFont.secondary)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func value(_ pace: Pace) -> Double? {
        pace == .swim ? setup.data.cssSecondsPer100 : setup.data.thresholdPaceSecondsPerKm
    }

    private func store(_ seconds: Double?, for pace: Pace) {
        if pace == .swim { setup.data.cssSecondsPer100 = seconds } else { setup.data.thresholdPaceSecondsPerKm = seconds }
    }

    /// The row's state as a value, so every tap goes through the same rules the tests check.
    private func entry(_ pace: Pace) -> PaceEntry {
        PaceEntry(value: value(pace), isOpen: open == pace,
                  range: pace == .swim ? Self.swimRange : Self.runRange,
                  start: pace == .swim ? Self.swimStart : Self.runStart)
    }

    private func apply(_ pace: Pace, _ change: (inout PaceEntry) -> Void) {
        var e = entry(pace)
        change(&e)
        if e.value != value(pace) { store(e.value, for: pace) }
        if e.isOpen { open = pace } else if open == pace { open = nil }
    }

    /// A pace: its value as a button that opens two wheels, minutes and seconds. Opening the wheels keeps nothing:
    /// a pace becomes the athlete's own only when a wheel is turned or "Use this pace" is tapped, and the wheels
    /// cannot land outside the range the plan accepts.
    private func paceRow(_ pace: Pace, sport: Sport, term: Term, label: String, detail: String,
                         unit: String) -> some View {
        let e = entry(pace)
        let isOpen = e.isOpen
        return VStack(alignment: .leading, spacing: BL.Space.m) {
            heading(sport: sport, term: term, label: label, detail: detail)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: BL.Space.s) { paceButtons(pace, e, label: label, unit: unit) }
                VStack(alignment: .leading, spacing: BL.Space.s) { paceButtons(pace, e, label: label, unit: unit) }
            }
            .padding(.leading, textInset)
            if isOpen {
                PaceWheels(seconds: e.wheelSeconds, range: e.range) { seconds in
                    apply(pace) { $0.turned(to: seconds) }
                }
                .transition(.opacity)
                Text("Pick a pace between \(OBFormat.mmss(e.range.lowerBound)) and \(OBFormat.mmss(e.range.upperBound)) \(unit).")
                    .font(BLFont.caption)
                    .foregroundStyle(BL.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, textInset)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder private func paceButtons(_ pace: Pace, _ e: PaceEntry, label: String, unit: String) -> some View {
        let current = e.value
        Button {
            apply(pace) { $0.toggle() }
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.xs) {
                Text(current.map { OBFormat.mmss($0) } ?? (e.isOpen ? "Close" : "Enter my pace"))
                    .font(BLFont.rowNumeral)
                if current != nil { Text(unit).font(BLFont.unit) }
            }
        }
        .buttonStyle(SecondaryButtonStyle(compact: true))
        .accessibilityLabel(current.map { "\(label), \(OBFormat.mmss($0)) \(unit)" } ?? "\(label), estimated for now")
        .accessibilityHint(e.isOpen ? "Closes the wheels" : "Opens wheels for minutes and seconds")
        if current != nil {
            Button("Use an estimate") { apply(pace) { $0.useEstimate() } }
                .buttonStyle(LinkButtonStyle(chevron: false))
                .padding(.leading, BL.Space.s)
        } else if e.isOpen {
            // The wheels open on a likely pace. It is only kept when the athlete says so.
            Button("Use \(OBFormat.mmss(e.wheelSeconds))") { apply(pace) { $0.useShown() } }
                .buttonStyle(SecondaryButtonStyle(compact: true))
                .accessibilityLabel("Use this pace, \(OBFormat.mmss(e.wheelSeconds)) \(unit)")
        }
    }

    @ViewBuilder private var bikeRow: some View {
        if setup.data.hasPowerMeter {
            VStack(alignment: .leading, spacing: BL.Space.m) {
                heading(sport: .bike, term: .ftp, label: "Bike power (FTP)",
                        detail: "The hardest power you could hold for about an hour. Found with a 20 minute all out ride.")
                HStack(spacing: BL.Space.s) {
                    TextField("205", text: $bikeText)
                        .font(BLFont.rowNumeral)
                        .foregroundStyle(BL.textPrimary)
                        .keyboardType(.numberPad)
                        .focused($wattsFocused)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, BL.Space.l)
                        .frame(minWidth: wattsWidth, minHeight: 44)
                        .fixedSize(horizontal: true, vertical: false)
                        .background(BL.controlFill, in: Capsule())
                        .accessibilityLabel("Bike power in watts")
                    Text("watts").font(BLFont.unit).foregroundStyle(BL.textSecondary)
                }
                .padding(.leading, textInset)
                if !bikeText.trimmingCharacters(in: .whitespaces).isEmpty, OBFormat.parseWatts(bikeText) == nil {
                    Text("Use a whole number of watts, from 50 to 600.")
                        .font(BLFont.caption)
                        .foregroundStyle(BL.warning)
                }
            }
        } else {
            heading(sport: .bike, term: .ftp, label: "Bike power (FTP)",
                    detail: "Needs a power meter. You said you do not have one, so bike sessions use how hard it feels.")
        }
    }

    // MARK: Persistence

    /// Fill the watts box from the saved number the first time the sheet appears.
    private func loadOnce() {
        guard !loaded else { return }
        loaded = true
        if let ftp = setup.data.ftpWatts { bikeText = String(ftp) }
    }
}

/// One pace row of the effort numbers sheet as a value: what is kept, whether the wheels are open, and the rules
/// for each tap. Opening the wheels shows a likely pace and keeps nothing.
struct PaceEntry: Equatable {
    /// The athlete's own pace in seconds, or nil while it is an estimate.
    var value: Double?
    var isOpen = false
    let range: ClosedRange<Double>
    /// Where the wheels stand when there is no pace yet.
    let start: Double

    /// What the wheels show.
    var wheelSeconds: Double { value ?? start }

    /// Opens or closes the wheels. Never changes the pace.
    mutating func toggle() { isOpen.toggle() }

    /// A wheel was turned: the pace is the athlete's, held inside the range.
    mutating func turned(to seconds: Double) { value = Self.clamp(seconds, to: range) }

    /// "Use this pace": keeps what the wheels show and closes them.
    mutating func useShown() {
        value = Self.clamp(wheelSeconds, to: range)
        isOpen = false
    }

    /// Back to an estimate.
    mutating func useEstimate() {
        value = nil
        isOpen = false
    }

    static func clamp(_ seconds: Double, to range: ClosedRange<Double>) -> Double {
        min(max(seconds.rounded(), range.lowerBound), range.upperBound)
    }
}

/// Two system wheels, minutes and seconds. Every turn is reported in seconds, and a turn that lands outside the
/// range is brought back to its nearest end, so a pace the plan cannot use is never left showing.
private struct PaceWheels: View {
    @State private var minutes: Int
    @State private var seconds: Int
    private let range: ClosedRange<Double>
    private let minuteRange: ClosedRange<Int>
    private let onChange: (Double) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(seconds total: Double, range: ClosedRange<Double>, onChange: @escaping (Double) -> Void) {
        let whole = Int(PaceEntry.clamp(total, to: range))
        _minutes = State(initialValue: whole / 60)
        _seconds = State(initialValue: whole % 60)
        self.range = range
        minuteRange = Int(range.lowerBound) / 60...Int(range.upperBound) / 60
        self.onChange = onChange
    }

    var body: some View {
        HStack(spacing: 0) {
            Picker("Minutes", selection: $minutes) {
                ForEach(Array(minuteRange), id: \.self) { Text("\($0) min").tag($0) }
            }
            Picker("Seconds", selection: $seconds) {
                ForEach(0..<60, id: \.self) { Text(String(format: "%02d s", $0)).tag($0) }
            }
        }
        .pickerStyle(.wheel)
        .frame(height: 132)
        .onChange(of: minutes) { _, _ in report() }
        .onChange(of: seconds) { _, _ in report() }
    }

    private func report() {
        let asked = Double(minutes * 60 + seconds)
        let kept = PaceEntry.clamp(asked, to: range)
        if kept != asked {
            // The wheels settle on the nearest pace the plan accepts; that change reports itself.
            withAnimation(Motion(reduce: reduceMotion).quick) {
                minutes = Int(kept) / 60
                seconds = Int(kept) % 60
            }
            return
        }
        onChange(kept)
    }
}

/// Effort numbers as a sheet over Your plan: the content with a title and Done.
struct EffortNumbersSheet: View {
    @ObservedObject var setup: UserSetup
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                OnboardingNumbersStep(setup: setup)
                    .padding(.horizontal, BL.Space.gutter)
                    .padding(.top, BL.Space.s)
                    .padding(.bottom, BL.Space.xl)
                    .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(BL.background.ignoresSafeArea())
            .navigationTitle("Effort numbers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(BL.textPrimary)
    }
}
