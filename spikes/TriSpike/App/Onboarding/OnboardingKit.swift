import SwiftUI
import UIKit

// Shared pieces for the onboarding steps: page scaffold, section, note, day circles, toggle row,
// and the local plan preview math. Nothing here touches the network or the real plan engine.

// MARK: Page scaffold

/// One onboarding screen: the title in the screen title voice, one plain sentence on why we ask, then the content.
/// Inside an edit sheet the navigation bar already carries the title, so the page leaves it out.
struct OBPage<Content: View>: View {
    private let title: String
    private let why: String?
    private let content: Content
    @Environment(\.obInSheet) private var inSheet

    init(title: String, why: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.why = why
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
            if !inSheet || why != nil {
                VStack(alignment: .leading, spacing: BL.Space.s) {
                    if !inSheet {
                        Text(title)
                            .font(BLFont.screenTitle)
                            .foregroundStyle(BL.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if let why {
                        Text(why)
                            .font(BLFont.body)
                            .foregroundStyle(BL.textSecondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, inSheet ? BL.Space.s : BL.Space.l)
    }
}

private struct OBInSheetKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// True when a setup step is shown alone in an edit sheet instead of inside the setup flow.
    var obInSheet: Bool {
        get { self[OBInSheetKey.self] }
        set { self[OBInSheetKey.self] = newValue }
    }
}

/// A small note under a group or a control: footnote size, secondary ink, wraps freely.
struct OBNote: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(BLFont.caption)
            .foregroundStyle(BL.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A question inside a step: its heading with the content 8 pt beneath, so the 32 pt gap sits above the heading.
struct OBSection<Content: View>: View {
    var heading: String
    var sport: Sport? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            HStack(alignment: .center, spacing: BL.Space.s) {
                if let sport { SportDisc(sport: sport, size: 28).accessibilityHidden(true) }
                SectionHeading(heading)
            }
            content
        }
    }
}

// MARK: Toggle row

/// A system toggle with a title and one plain line under it. It is a row: place it on a group.
struct OBToggleRow: View {
    var title: String
    var detail: String
    var symbol: String? = nil
    @Binding var isOn: Bool
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(alignment: .top, spacing: BL.Space.m) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: glyphSize, weight: .semibold))
                        .foregroundStyle(BL.textPrimary)
                        .frame(width: glyphWidth)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(BLFont.bodyEmphasis).foregroundStyle(BL.textPrimary)
                    Text(detail).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                }
            }
        }
        .tint(BL.accent)
        .frame(minHeight: 44)
    }
}

// MARK: Weekdays

enum OBDays {
    /// Monday first. Values are Calendar weekday numbers, 1 = Sunday.
    static let order = [2, 3, 4, 5, 6, 7, 1]
    static func short(_ day: Int) -> String {
        switch day { case 2: "Mon"; case 3: "Tue"; case 4: "Wed"; case 5: "Thu"; case 6: "Fri"; case 7: "Sat"; default: "Sun" }
    }
    static func full(_ day: Int) -> String {
        switch day { case 2: "Monday"; case 3: "Tuesday"; case 4: "Wednesday"; case 5: "Thursday"; case 6: "Friday"; case 7: "Saturday"; default: "Sunday" }
    }
}

/// Seven weekday circles, Monday first, each 44 pt. Chosen days are filled with the accent, the others with the
/// quiet control fill. Wraps to a grid at large text sizes.
struct OBDayChips: View {
    var selected: Set<Int>
    /// Days that can be toggled. Others are dimmed and inert.
    var enabled: Set<Int> = Set(OBDays.order)
    var onTap: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if type >= .xxxLarge {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: BL.Space.s)], spacing: BL.Space.s) {
                ForEach(OBDays.order, id: \.self) { chip($0, wide: true) }
            }
        } else {
            HStack(spacing: BL.Space.xs) {
                ForEach(OBDays.order, id: \.self) { chip($0, wide: false).frame(maxWidth: .infinity) }
            }
        }
    }

    private func chip(_ day: Int, wide: Bool) -> some View {
        let on = selected.contains(day)
        let can = enabled.contains(day)
        return Button { onTap(day) } label: {
            Text(OBDays.short(day))
                // Chosen is said twice: the fill, and a heavier word.
                .font(BLFont.secondary.weight(on ? .bold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(on ? BL.onAccent : BL.textPrimary)
                // A capsule 44 pt square is a circle; on a narrow phone it narrows a little and keeps its height.
                .frame(maxWidth: wide ? .infinity : 44, minHeight: 44)
                .background(on ? BL.accent : BL.controlFill, in: Capsule())
                .overlay {
                    if contrast == .increased, !on { Capsule().strokeBorder(BL.separatorHighContrast, lineWidth: 1) }
                }
                .opacity(can ? 1 : 0.45)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
        .disabled(!can)
        .sensoryFeedback(.selection, trigger: on)
        .accessibilityLabel(OBDays.full(day))
        .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

// MARK: Race helpers

extension RaceChoice {
    /// Weeks of lead time that suit this race. Matches `typicalWeeks`.
    var obWeeksRange: ClosedRange<Int> {
        switch self { case .superSprint, .sprint: 8...12; case .olympic: 10...16; case .half: 14...24 }
    }
    /// "a Sprint plan", "an Olympic plan".
    var obPlanPhrase: String {
        switch self { case .superSprint: "a super sprint plan"; case .sprint: "a Sprint plan"; case .olympic: "an Olympic plan"; case .half: "a half iron plan" }
    }
    /// "a Sprint race", "an Olympic race".
    var obRacePhrase: String {
        switch self { case .superSprint: "a super sprint race"; case .sprint: "a Sprint race"; case .olympic: "an Olympic race"; case .half: "a half iron (70.3) race" }
    }
    /// Hours a week below which the race gets tight, and above which it is more than most people need.
    var obHoursFloor: Int { switch self { case .superSprint: 3; case .sprint: 3; case .olympic: 5; case .half: 8 } }
    var obHoursCeiling: Int { switch self { case .superSprint: 6; case .sprint: 8; case .olympic: 10; case .half: 14 } }
}

// MARK: Number formatting and parsing

enum OBFormat {
    /// 105 -> "1:45"
    static func mmss(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return "\(total / 60):" + String(format: "%02d", total % 60)
    }

    /// "1:45" -> 105. Returns nil for anything that is not minutes:seconds inside the range.
    static func parseMMSS(_ text: String, range: ClosedRange<Double>) -> Double? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count == 2, let m = Int(parts[0]), let s = Int(parts[1]), m >= 0, (0..<60).contains(s) else { return nil }
        let total = Double(m * 60 + s)
        return range.contains(total) ? total : nil
    }

    static func parseWatts(_ text: String) -> Int? {
        guard let w = Int(text.trimmingCharacters(in: .whitespaces)), (50...600).contains(w) else { return nil }
        return w
    }

    /// 275 -> "4 h 35 min", 40 -> "40 min"
    static func duration(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        if m == 0 { return "\(h) h" }
        return "\(h) h \(m) min"
    }

    static func plural(_ n: Int, _ one: String, _ many: String) -> String { n == 1 ? "\(n) \(one)" : "\(n) \(many)" }
}

// MARK: Plan preview, computed locally from the setup

struct OBPhase: Identifiable {
    let id: Int
    let term: Term
    let name: String
    let weeks: Int
    let blurb: String
    let opacity: Double
}

struct OBFirstWeekItem: Identifiable {
    let id: Int
    let day: Int
    let sport: Sport
    let name: String
    let minutes: Int
    let isTest: Bool
    /// The session's steps, so the preview can draw it as a chart.
    var steps: [PlanStep] = []
}

/// The plan preview. Every number comes from the engine through `EngineAdapter.preview`, so the preview, Today and
/// Week agree: the same plan is built from the same answers.
@MainActor
enum OBPlan {
    static var dateRange: ClosedRange<Date> {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date()
        let far = cal.date(byAdding: .year, value: 3, to: tomorrow) ?? tomorrow
        return tomorrow...far
    }

    /// Whole weeks from today to the date, rounded down.
    static func weeksUntil(_ date: Date, from now: Date = Date()) -> Int {
        let cal = Calendar.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        return max(0, days / 7)
    }

    static func model(_ d: SetupData) -> EngineModel { EngineAdapter.shared.preview(for: d) }

    /// Weeks in the plan the engine builds for these answers.
    static func planWeeks(_ d: SetupData) -> Int { model(d).totalWeeks }

    /// Phase lengths in weeks, from the engine's plan.
    static func phaseWeeks(_ d: SetupData) -> [(Phase, Int)] { model(d).phases }

    static func phases(for d: SetupData) -> [OBPhase] {
        let list = phaseWeeks(d)
        if d.noRaceYet {
            return [OBPhase(id: 0, term: .base, name: "Base", weeks: planWeeks(d),
                            blurb: "Mostly easy swimming, riding and running to build a steady habit. When you pick a race, the plan grows from here.",
                            opacity: 0.45)]
        }
        func blurb(_ p: Phase) -> String {
            switch p {
            case .base: d.isGentleStart
                ? "Easy building. Only easy sessions, with no hard efforts yet, so your body gets used to training."
                : "Easy building. Mostly easy training that builds a steady habit."
            case .build: d.isGentleStart
                ? "Your sessions get a little longer. They stay easy or steady, with no hard efforts."
                : "Harder sessions are added. Your weekly time stays steady."
            case .peak: d.isGentleStart
                ? "Your biggest weeks, still easy or steady, to get you ready for race day."
                : "Your biggest weeks, with sessions that feel like race day."
            case .taper: "Lighter weeks, so you arrive fresh."
            }
        }
        func opacity(_ p: Phase) -> Double {
            switch p { case .base: 0.25; case .build: 0.5; case .peak: 0.75; case .taper: 1.0 }
        }
        return list.enumerated().map { i, entry in
            OBPhase(id: i, term: entry.0.glossaryTerm, name: entry.0.displayName, weeks: entry.1, blurb: blurb(entry.0), opacity: opacity(entry.0))
        }
    }

    /// Sessions in an average full week of the engine's plan.
    static func sessionsPerWeek(_ d: SetupData) -> Int { model(d).sessionsPerWeek }

    /// The sessions of the first week with at least three sessions, as the engine placed them.
    static func firstWeek(_ d: SetupData) -> [OBFirstWeekItem] {
        let m = model(d)
        let cal = m.calendar
        return m.firstWeekSessions.enumerated().map { i, s in
            let day = s.scheduledDate.map { cal.component(.weekday, from: $0) } ?? 2
            return OBFirstWeekItem(id: i, day: day, sport: s.sport, name: s.name, minutes: s.minutes, isTest: s.isTest, steps: s.steps)
        }
    }
}
