import SwiftUI

// The shared pieces of the design system (DESIGN.md, Components). Three surface levels: the canvas, a group
// (`.group()`, `RowGroup`) and at most one `Plate` per screen. Pieces placed on a plate read `\.onPlate` and
// switch to the plate's own colours.

// MARK: Sport identity: color, symbol and word, always together

extension Sport {
    var ink: Color {
        switch self { case .swim: BL.swimInk; case .bike: BL.bikeInk; case .run: BL.runInk }
    }
    var fill: Color {
        switch self { case .swim: BL.swimFill; case .bike: BL.bikeFill; case .run: BL.runFill }
    }
    /// Solid disc colour behind this sport's glyph on the canvas or a group.
    var tint: Color {
        switch self { case .swim: BL.swimTint; case .bike: BL.bikeTint; case .run: BL.runTint }
    }
    var playerInk: Color {
        switch self { case .swim: BL.Player.swimInk; case .bike: BL.Player.bikeInk; case .run: BL.Player.runInk }
    }
    /// Sport colours on the plate: the dark palette's ink and fill in both appearances, the same the player uses.
    var plateInk: Color { playerInk }
    var plateFill: Color {
        switch self { case .swim: BL.Player.swimFill; case .bike: BL.Player.bikeFill; case .run: BL.Player.runFill }
    }
}

// MARK: Plate

/// The one dark surface a screen may carry. It holds the thing you came for: the session chart, the season, the
/// race. Never nested, never inside a group, and no buttons on it: actions sit under it. Charts on it are drawn
/// with `onBlack: true`.
struct Plate<Content: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    private let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    var body: some View {
        content
            .foregroundStyle(BL.onPlate)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(BL.Space.platePadding)
            .background(BL.plate, in: RoundedRectangle(cornerRadius: BL.Radius.hero, style: .continuous))
            .overlay {
                if contrast == .increased {
                    RoundedRectangle(cornerRadius: BL.Radius.hero, style: .continuous)
                        .strokeBorder(BL.separatorHighContrast, lineWidth: 1)
                }
            }
            .environment(\.onPlate, true)
            .accessibilityElement(children: .contain)
    }
}

// MARK: Groups and rows

/// Rows on one group surface, with a divider between them inset to the text edge. Each child is one row and is
/// padded here, so a row is just its content. Pass a larger `dividerInset` when rows start with a glyph.
struct RowGroup<Content: View>: View {
    var dividerInset: CGFloat = BL.Space.rowH
    /// False when rows pad themselves.
    var padded: Bool = true
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 { RowDivider(inset: dividerInset) }
                    if padded { row.groupRow() } else { row }
                }
            }
        }
        .group(padded: false)
    }
}

/// The divider between two rows of a group.
struct RowDivider: View {
    var inset: CGFloat = BL.Space.rowH
    @Environment(\.onPlate) private var onPlate
    var body: some View {
        Rectangle()
            .fill(onPlate ? BL.plateRaised : BL.separator)
            .frame(height: 1)
            .padding(.leading, inset)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Row padding inside a group: 12 pt above and below, 16 pt at the sides, at least 44 pt tall, the whole row tappable.
    func groupRow() -> some View {
        self
            .padding(.vertical, BL.Space.rowV)
            .padding(.horizontal, BL.Space.rowH)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// A section head: sentence case, primary ink, read as a header. Sits on the canvas with 32 pt above and 8 pt below.
struct SectionHeading: View {
    var text: String
    var trailing: String? = nil
    @Environment(\.onPlate) private var onPlate

    init(_ text: String, trailing: String? = nil) { self.text = text; self.trailing = trailing }
    init(text: String, trailing: String? = nil) { self.text = text; self.trailing = trailing }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
                title
                Spacer(minLength: 0)
                trailingText
            }
            VStack(alignment: .leading, spacing: 2) { title; trailingText }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(trailing.map { "\(text), \($0)" } ?? text)
        .accessibilityAddTraits(.isHeader)
    }

    private var title: some View {
        Text(text).font(BLFont.heading).foregroundStyle(onPlate ? BL.onPlate : BL.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var trailingText: some View {
        if let trailing {
            Text(trailing).font(BLFont.secondary.monospacedDigit())
                .foregroundStyle(onPlate ? BL.onPlateSecondary : BL.textSecondary)
                .lineLimit(1)
        }
    }
}

/// The sport glyph in sport ink on a solid sport tint circle. A brick shows two discs that overlap a little.
/// On the plate the disc is `plateRaised` with the plate's sport ink. VoiceOver reads the sport word.
struct SportDisc: View {
    var sport: Sport
    var second: Sport? = nil
    /// 28 in rows, 36 beside a session name.
    var size: CGFloat = 28
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1
    @Environment(\.onPlate) private var onPlate

    private var diameter: CGFloat { size * min(scale, 1.6) }

    var body: some View {
        HStack(spacing: -diameter * 0.18) {
            disc(sport)
            if let second { disc(second) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(second.map { "\(sport.word) then \($0.word.lowercased())" } ?? sport.word)
    }

    private func disc(_ s: Sport) -> some View {
        Image(systemName: s.symbol())
            .font(.system(size: diameter * 0.5, weight: .semibold))
            .foregroundStyle(onPlate ? s.plateInk : s.ink)
            .frame(width: diameter, height: diameter)
            .background(onPlate ? BL.plateRaised : s.tint, in: Circle())
    }
}

/// A settings-shaped row: optional leading glyph, title, trailing value, chevron when it navigates.
/// Wrap it in a `NavigationLink` or a `Button`; inside `RowGroup` it is padded for you.
struct ValueRow: View {
    var symbol: String? = nil
    var title: String
    var value: String? = nil
    var chevron: Bool = true
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        HStack(spacing: BL.Space.m) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(BL.textPrimary)
                    .frame(width: glyphWidth)
                    .accessibilityHidden(true)
            }
            if type.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 2) { titleText; valueText }
                Spacer(minLength: 0)
            } else {
                titleText
                Spacer(minLength: BL.Space.s)
                valueText
            }
            if chevron { RowChevron() }
        }
        .accessibilityElement(children: .combine)
    }

    private var titleText: some View {
        Text(title).font(BLFont.body).foregroundStyle(BL.textPrimary)
            .multilineTextAlignment(.leading)
    }

    @ViewBuilder private var valueText: some View {
        if let value {
            Text(value).font(BLFont.body).foregroundStyle(BL.textSecondary)
                .multilineTextAlignment(type.isAccessibilitySize ? .leading : .trailing)
        }
    }
}

/// The small chevron of a row that navigates.
struct RowChevron: View {
    @Environment(\.onPlate) private var onPlate
    var body: some View {
        Image(systemName: "chevron.right")
            .font(BLFont.caption.weight(.semibold))
            .foregroundStyle(onPlate ? BL.onPlateSecondary : BL.textSecondary)
            .accessibilityHidden(true)
    }
}

/// One answer among several: title, an optional line under it, and a mark that is always there. The mark is a filled
/// check in the accent when chosen and an empty circle when not, so choosing never changes the row's size.
struct ChoiceRow: View {
    var selected: Bool
    var title: String
    var detail: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: BL.Space.m) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(BLFont.bodyEmphasis).foregroundStyle(BL.textPrimary)
                    if let detail {
                        Text(detail).font(BLFont.secondary).foregroundStyle(BL.textSecondary)
                    }
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                ChoiceMark(selected: selected)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(CardPressStyle(radius: 0))
        .sensoryFeedback(.selection, trigger: selected) { _, now in now }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}

/// The mark at the end of a choice: always present, cross-fading between chosen and not.
struct ChoiceMark: View {
    var selected: Bool
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 22
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(selected ? BL.accent : BL.textSecondary)
            .contentTransition(.symbolEffect(.replace))
            .animation(Motion(reduce: reduceMotion).quick, value: selected)
            .accessibilityHidden(true)
    }
}

/// How far along a session is, as a row's trailing mark: done is a filled check, planned is a chevron (the row
/// opens the session), skipped is a minus. Never an empty circle on a row that navigates.
struct StateMark: View {
    var state: SessionState
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = 17
    @Environment(\.onPlate) private var onPlate

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(ink)
            .accessibilityLabel(word)
    }

    private var symbol: String {
        switch state { case .done: "checkmark.circle.fill"; case .planned: "chevron.right"; case .skipped: "minus.circle" }
    }
    private var word: String {
        switch state { case .done: "Done"; case .planned: "Planned"; case .skipped: "Skipped" }
    }
    private var ink: Color {
        if state == .done { return onPlate ? Color(hex: Theme.active.dark.success) : BL.success }
        return onPlate ? BL.onPlateSecondary : BL.textSecondary
    }
}

// MARK: Readout: a value with its unit, and the label beneath

struct Readout: View {
    var label: String
    var value: String
    var unit: String = ""
    /// Numerals are primary ink (or the plate's ink). Kept for callers from before the redesign; ignored on a plate.
    var ink: Color? = nil
    /// When set, the label opens the glossary entry for this word.
    var term: Term? = nil
    var estimated = false
    /// Value font. Pass `BLFont.numeralL` for the headline readout of a plate.
    var valueFont: Font = BLFont.numeralM
    var alignment: HorizontalAlignment = .leading
    @Environment(\.onPlate) private var onPlate

    private var valueInk: Color { onPlate ? BL.onPlate : (ink ?? BL.textPrimary) }
    private var quietInk: Color { onPlate ? BL.onPlateSecondary : BL.textSecondary }

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            // Value and unit stay on one line when they fit, and stack (unit under value) when the cell is narrow,
            // so a pace such as 1:45 /100m never breaks inside its own characters.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text(value).font(valueFont).foregroundStyle(valueInk).lineLimit(1).fixedSize()
                    if !unit.isEmpty { Text(unit).font(BLFont.unit).foregroundStyle(quietInk).lineLimit(1).fixedSize() }
                }
                VStack(alignment: alignment, spacing: 0) {
                    Text(value).font(valueFont).foregroundStyle(valueInk).lineLimit(1).minimumScaleFactor(0.6)
                    if !unit.isEmpty { Text(unit).font(BLFont.unit).foregroundStyle(quietInk).lineLimit(1) }
                }
            }
            if let term {
                JargonText(term: term, label: label, font: BLFont.label, ink: quietInk)
            } else {
                Text(label).font(BLFont.label).foregroundStyle(quietInk)
            }
            if estimated {
                // An estimate is a fact about the number, not a warning: secondary ink, never orange.
                JargonText(term: .estimated, label: "estimate", font: BLFont.caption, ink: quietInk)
            }
        }
        // A readout with a glossary link keeps its children, so VoiceOver can reach the link.
        .accessibilityElement(children: term == nil && !estimated ? .combine : .contain)
    }
}

struct ReadoutGrid: View {
    var items: [Readout]
    /// Most readouts in one row. Four across is too tight for a pace with its unit.
    var maxColumns: Int? = nil
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.onPlate) private var onPlate
    var body: some View {
        let columns = type >= .accessibility1 ? 1 : (type >= .xxxLarge ? 2 : min(items.count, maxColumns ?? items.count))
        Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 12) {
            ForEach(Array(stride(from: 0, to: items.count, by: columns)), id: \.self) { row in
                GridRow {
                    ForEach(row..<min(row + columns, items.count), id: \.self) { i in
                        // Top aligned so every value in the row shares one line, whatever it stacks to.
                        HStack(alignment: .top, spacing: 12) {
                            if i != row { Rectangle().fill(onPlate ? BL.plateRaised : BL.separator).frame(width: 1) }
                            items[i]
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    }
                }
            }
        }
    }
}

// MARK: ReasonLine: appears only when a rule changed something

struct ReasonLine: View {
    var text: String
    var rule: String = "Why this changed: when three similar sessions all go better or worse than the target, the plan moves the target a little. It does this at most once every 2 weeks."
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.onPlate) private var onPlate
    @ScaledMetric(relativeTo: .subheadline) private var glyphWidth: CGFloat = 20

    var body: some View {
        Button {
            withAnimation(Motion(reduce: reduceMotion).layout) { expanded.toggle() }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: BL.Space.s) {
                    Image(systemName: "arrow.triangle.branch").font(BLFont.caption.weight(.semibold))
                        .frame(width: glyphWidth, alignment: .leading)
                    Text(text).font(BLFont.secondary).multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").font(BLFont.caption.weight(.semibold))
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                }
                if expanded {
                    Text(rule).font(BLFont.caption).multilineTextAlignment(.leading)
                        .padding(.leading, glyphWidth + BL.Space.s)
                        .transition(.opacity)
                }
            }
            .foregroundStyle(onPlate ? BL.onPlateSecondary : BL.textSecondary)
            // Tap target: text height plus 24 pt (44 pt for one line) without changing the layout.
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .padding(.vertical, -12)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityValue(expanded ? rule : "explanation hidden")
        .accessibilityHint(expanded ? "Hides the explanation" : "Shows the explanation")
    }
}

// MARK: Buttons

/// How a button answers a finger: it sinks a little and dims the moment it is touched, and comes back on a soft
/// spring. Under Reduce Motion it only dims. An ordinary press gives no haptic: haptics mark commits, and the
/// control that commits something gives its own.
struct PressFeel: ViewModifier {
    var isPressed: Bool
    var scale: CGFloat = 0.97
    var dim: Double = 0.75
    /// True only where the press itself is the event.
    var haptic = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        let motion = Motion(reduce: reduceMotion)
        content
            .opacity(isPressed ? dim : 1)
            .scaleEffect(isPressed && !reduceMotion ? scale : 1)
            .animation(isPressed ? motion.pressIn : motion.pressOut, value: isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.7), trigger: isPressed) { _, pressed in pressed && isEnabled && haptic }
    }
}

/// The one primary action of a screen region: a full width capsule in the accent, at least 52 pt tall.
/// Buttons sit under the plate, never on it; if one does land on a plate it takes the signal so it stays readable.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.onPlate) private var onPlate
        @Environment(\.colorSchemeContrast) private var contrast
        var body: some View {
            configuration.label
                .font(BLFont.bodyEmphasis)
                .multilineTextAlignment(.center)
                .foregroundStyle(onPlate ? BL.onSignal : BL.onAccent)
                .padding(.horizontal, BL.Space.xl)
                .padding(.vertical, BL.Space.s)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(onPlate ? BL.signal : BL.accent, in: Capsule())
                .contentShape(Capsule())
                .modifier(PressFeel(isPressed: configuration.isPressed))
        }
    }
}

/// The quiet partner of the primary button: the same capsule in the control fill with a primary ink label and no
/// outline. `compact` hugs its label and is 44 pt tall.
struct SecondaryButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, compact: compact)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let compact: Bool
        @Environment(\.onPlate) private var onPlate
        @Environment(\.colorSchemeContrast) private var contrast
        var body: some View {
            configuration.label
                .font(BLFont.bodyEmphasis)
                .multilineTextAlignment(.center)
                .foregroundStyle(onPlate ? BL.onPlate : BL.textPrimary)
                .padding(.horizontal, compact ? BL.Space.l : BL.Space.xl)
                .padding(.vertical, BL.Space.s)
                .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 44 : 52)
                .background(onPlate ? BL.plateRaised : BL.controlFill, in: Capsule())
                .overlay {
                    if contrast == .increased {
                        Capsule().strokeBorder(BL.separatorHighContrast, lineWidth: 1)
                    }
                }
                .contentShape(Capsule())
                .modifier(PressFeel(isPressed: configuration.isPressed))
        }
    }
}

/// A text button that reads as one without colour: primary ink, semibold, a small chevron after it.
/// 44 pt tap height without changing the layout.
struct LinkButtonStyle: ButtonStyle {
    var chevron: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, chevron: chevron)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let chevron: Bool
        @Environment(\.onPlate) private var onPlate
        var body: some View {
            HStack(alignment: .firstTextBaseline, spacing: BL.Space.xs) {
                configuration.label.font(BLFont.bodyEmphasis).multilineTextAlignment(.leading)
                if chevron {
                    Image(systemName: "chevron.right").font(BLFont.caption.weight(.bold)).accessibilityHidden(true)
                }
            }
            .foregroundStyle(onPlate ? BL.onPlate : BL.textPrimary)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
            .padding(.vertical, -11)
            .modifier(PressFeel(isPressed: configuration.isPressed, scale: 1, dim: 0.6))
        }
    }
}

/// For a tappable plate or row: it sinks a hair and takes a faint wash of ink while held.
struct CardPressStyle: ButtonStyle {
    /// Corner radius of the thing being pressed, so the wash matches its shape. 0 for a row inside a group.
    var radius: CGFloat = BL.Radius.group

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, radius: radius)
    }

    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let radius: CGFloat
        @Environment(\.onPlate) private var onPlate
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        var body: some View {
            let motion = Motion(reduce: reduceMotion)
            let pressed = configuration.isPressed
            configuration.label
                .overlay {
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .fill((onPlate ? BL.onPlate : BL.textPrimary).opacity(pressed ? (onPlate ? 0.08 : 0.04) : 0))
                        .allowsHitTesting(false)
                }
                .scaleEffect(pressed && !reduceMotion && radius > 0 ? 0.985 : 1)
                .animation(pressed ? motion.pressIn : motion.pressOut, value: pressed)
        }
    }
}

/// For a button that draws itself (a player button, a stepper): only the press feel, nothing else.
struct PressScaleStyle: ButtonStyle {
    var scale: CGFloat = 0.97
    var haptic = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(PressFeel(isPressed: configuration.isPressed, scale: scale, dim: 0.85, haptic: haptic))
    }
}

// MARK: Pinned action bar

/// The actions of a screen, pinned above the home indicator on the system bar material with a hairline on top.
/// Attach with `.pinnedActionBar { ... }` on the scroll view.
struct PinnedActionBar<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: BL.Space.s) { content }
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.m)
            .padding(.bottom, BL.Space.s)
            .frame(maxWidth: .infinity)
            .background(.bar)
            .overlay(alignment: .top) {
                Rectangle().fill(BL.separator).frame(height: 0.5).accessibilityHidden(true)
            }
    }
}

extension View {
    /// Pins an action bar to the bottom safe area; scrolling content passes under its material.
    func pinnedActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) { PinnedActionBar { bar() } }
    }
}

// MARK: Week strip (Today only)

/// The week as seven cells: weekday, the date in a circle (today wears the accent), the sport, and a small chart
/// whose fill carries the state (solid done, hollow planned, hollow with a slash skipped). A rest day shows its
/// weekday and date and nothing else, so no key is needed. At accessibility sizes it is a list of rows.
struct WeekStrip: View {
    var days: [PlanDay]
    var onSelect: (PlanDay) -> Void = { _ in }
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        if type >= .accessibility1 {
            RowGroup {
                ForEach(days) { d in
                    // Rest days have nothing to open, so they are static rows rather than dead buttons.
                    if d.sessions.isEmpty {
                        DayRowCompact(day: d)
                    } else {
                        Button { onSelect(d) } label: { DayRowCompact(day: d) }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the session")
                    }
                }
            }
        } else {
            HStack(alignment: .top, spacing: 0) {
                ForEach(days) { d in
                    if d.sessions.isEmpty {
                        DayCell(day: d).frame(maxWidth: .infinity)
                    } else {
                        Button { onSelect(d) } label: { DayCell(day: d).frame(maxWidth: .infinity) }
                            .buttonStyle(PressScaleStyle(scale: 0.94))
                            .accessibilityHint("Opens the session")
                    }
                }
            }
        }
    }
}

/// The marks of the week strip explain themselves since the redesign (a rest day is simply empty), so the key draws nothing.
@available(*, deprecated, message: "The week strip needs no key")
struct WeekStripKey: View {
    var body: some View { EmptyView() }
}

private let weekdayFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEE"; return f }()
private let dayNumberFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "d"; return f }()
private let weekdayLongFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "EEEE d"; return f }()

struct DayCell: View {
    var day: PlanDay
    // Every metric scales with the text so the cell grows as one unit instead of clipping.
    @ScaledMetric(relativeTo: .caption2) private var cellHeight: CGFloat = 92
    @ScaledMetric(relativeTo: .body) private var dateCircle: CGFloat = 32
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 17
    @ScaledMetric(relativeTo: .caption2) private var chartHeight: CGFloat = 18
    @ScaledMetric(relativeTo: .caption2) private var chartWidth: CGFloat = 30

    /// One glyph per sport of the day, at most two: a brick is two, and so are two sessions.
    private var sports: [Sport] {
        guard let first = day.sessions.first else { return [] }
        if let second = first.brickSecond { return [first.sport, second] }
        if day.sessions.count > 1 { return [first.sport, day.sessions[1].sport] }
        return [first.sport]
    }

    var body: some View {
        // Fixed slots (weekday, date, glyph, chart) so the four rows line up across all seven cells.
        VStack(spacing: 0) {
            Text(weekdayFormatter.string(from: day.date))
                .blWeekday()
                .foregroundStyle(day.isToday ? BL.textPrimary : BL.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(dayNumberFormatter.string(from: day.date))
                .font(BLFont.rowNumeral)
                .foregroundStyle(day.isToday ? BL.onAccent : BL.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: dateCircle, height: dateCircle)
                .background { if day.isToday { Circle().fill(BL.accent) } }
                .padding(.top, BL.Space.xs)
            HStack(spacing: 1) {
                ForEach(Array(sports.enumerated()), id: \.offset) { _, sport in
                    Image(systemName: sport.symbol()).foregroundStyle(sport.ink)
                }
            }
            .font(.system(size: sports.count > 1 ? glyphSize * 0.8 : glyphSize, weight: .semibold))
            .frame(height: glyphSize + 4)
            .padding(.top, 6)
            VStack(spacing: 2) {
                ForEach(day.sessions.prefix(2)) { session in
                    ProfileView(steps: session.steps, mode: .state(session.state),
                                height: day.sessions.count > 1 ? (chartHeight - 2) / 2 : chartHeight, compact: true)
                }
            }
            .frame(width: min(chartWidth, 40), height: chartHeight, alignment: .bottom)
            .padding(.top, BL.Space.xs)
        }
        .frame(minWidth: 40, minHeight: cellHeight, alignment: .top)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dayLabel)
    }

    private var dayLabel: String {
        let name = weekdayLongFormatter.string(from: day.date)
        guard !day.sessions.isEmpty else { return "\(name), rest" + (day.isToday ? ", today" : "") }
        let parts = day.sessions.map { s -> String in
            let sport = s.brickSecond.map { "\(s.sport.word) then \($0.word.lowercased())" } ?? s.sport.word
            let state = s.state == .done ? "done" : s.state == .skipped ? "skipped" : "planned"
            return "\(sport), \(state)"
        }
        return ([name] + parts).joined(separator: ", ") + (day.isToday ? ", today" : "")
    }
}

struct DayRowCompact: View {
    var day: PlanDay
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(weekdayLongFormatter.string(from: day.date)).font(BLFont.bodyEmphasis).foregroundStyle(BL.textPrimary)
            Text(day.sessions.isEmpty ? "Rest" : day.sessions.map(\.chipWord).joined(separator: ", "))
                .font(BLFont.body)
                .foregroundStyle(BL.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Season band: the plan, one segment per week

/// Where the current week sits in the plan, and what is special about it. Shared by the band and the phase sheet.
@MainActor
enum SeasonPosition {
    /// Position of the current week inside its phase, derived from `Demo.phases`.
    static var current: (phase: Phase, index: Int, length: Int) {
        var start = 1
        for (phase, length) in Demo.phases {
            if Demo.currentWeek < start + length { return (phase, Demo.currentWeek - start + 1, length) }
            start += length
        }
        guard let last = Demo.phases.last else { return (.base, 1, 1) }
        return (last.0, last.1, last.1)
    }

    /// Where you are inside the phase, a fact the navigation title does not already carry.
    static var subtitle: String { "Week \(current.index) of \(current.length) in this phase" }

    /// The one special thing about this week or the next, as an explained term.
    static var note: (term: Term, label: String)? {
        let p = current
        if Demo.testWeeks.contains(Demo.currentWeek) { return (.testWeek, "This is a test week") }
        if Demo.recoveryWeeks.contains(Demo.currentWeek + 1) { return (.recoveryWeek, "Next week is a recovery week") }
        if p.index == p.length,
           let i = Demo.phases.firstIndex(where: { $0.0 == p.phase }), i + 1 < Demo.phases.count {
            let next = Demo.phases[i + 1].0
            return (next.glossaryTerm, "Next week starts the \(next.rawValue) phase")
        }
        return nil
    }

    /// The whole position in one spoken sentence.
    static var headerLabel: String {
        var s = "\(current.phase.displayName) phase, week \(Demo.currentWeek) of \(Demo.totalWeeks), \(current.index) of \(current.length) in this phase"
        if let note { s += ", \(note.label.lowercased())" }
        return s
    }
}

/// The season as one segment per week, drawn on a plate. Weeks behind you are bright, the current week carries the
/// signal, weeks ahead are quiet. A test week has a dot above its segment and a recovery week is drawn shorter.
/// The whole band is one button that opens the phase sheet. Pass values to draw a plan other than the live one.
struct SeasonBand: View {
    var phases: [(Phase, Int)]? = nil
    var currentWeek: Int? = nil
    var testWeeks: Set<Int>? = nil
    var recoveryWeeks: Set<Int>? = nil
    /// False where the band is a picture only (the plan preview in setup).
    var opensSheet: Bool = true
    var accessibilityText: String? = nil

    @State private var showingPhases = false
    @Environment(\.onPlate) private var onPlate
    @ScaledMetric(relativeTo: .footnote) private var segmentHeight: CGFloat = 14

    private static let dot: CGFloat = 4
    private static let dotGap: CGFloat = 3

    var body: some View {
        let band = drawing
            .frame(height: segmentHeight + Self.dot + Self.dotGap)
            .frame(maxWidth: .infinity)
        if opensSheet {
            Button { showingPhases = true } label: {
                band
                    // 44 pt tap height without changing the layout.
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .padding(.vertical, -12)
            }
            .buttonStyle(PressScaleStyle(scale: 1))
            .accessibilityLabel(accessibilityText ?? SeasonPosition.headerLabel)
            .accessibilityHint("Shows the parts of your plan")
            .sheet(isPresented: $showingPhases) { PhaseSheet() }
        } else {
            band
                .accessibilityElement()
                .accessibilityLabel(accessibilityText ?? SeasonPosition.headerLabel)
        }
    }

    private var drawing: some View {
        let phases = phases ?? Demo.phases
        let current = currentWeek ?? Demo.currentWeek
        let tests = testWeeks ?? Demo.testWeeks
        let recoveries = recoveryWeeks ?? Demo.recoveryWeeks
        // On the plate: bright past, signal now, quiet ahead. Off the plate the same order in the page's own inks.
        let past = onPlate ? BL.onPlate : BL.textPrimary
        let now = onPlate ? BL.signal : BL.accent
        let ahead = onPlate ? BL.onPlateSecondary : BL.textSecondary
        let radius = BL.Radius.block
        let full = segmentHeight
        return Canvas { ctx, size in
            let weeks = phases.reduce(0) { $0 + $1.1 }
            guard weeks > 0 else { return }
            let weekGap: CGFloat = 2, phaseGap: CGFloat = 6
            let gaps = weekGap * CGFloat(weeks - phases.count) + phaseGap * CGFloat(max(0, phases.count - 1))
            let width = max(1, (size.width - gaps) / CGFloat(weeks))
            let baseline = size.height
            var x: CGFloat = 0
            var week = 1
            for (_, length) in phases {
                for _ in 0..<length {
                    let h = recoveries.contains(week) ? full * 0.6 : full
                    let rect = CGRect(x: x, y: baseline - h, width: width, height: h)
                    let color = week < current ? past : (week == current ? now : ahead)
                    ctx.fill(Path(roundedRect: rect, cornerRadius: min(radius, width / 2)), with: .color(color))
                    if tests.contains(week) {
                        let d = Self.dot
                        let dot = CGRect(x: x + (width - d) / 2, y: baseline - full - Self.dotGap - d, width: d, height: d)
                        ctx.fill(Path(ellipseIn: dot), with: .color(color))
                    }
                    x += width + weekGap
                    week += 1
                }
                x += phaseGap - weekGap
            }
        }
    }
}

/// What the dot and the short segment on the season band mean, as one line with each name explained.
struct SeasonBandNotes: View {
    @Environment(\.onPlate) private var onPlate
    var body: some View {
        let ink = onPlate ? BL.onPlateSecondary : BL.textSecondary
        ViewThatFits(in: .horizontal) {
            HStack(spacing: BL.Space.l) { test(ink); recovery(ink); Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: BL.Space.s) { test(ink); recovery(ink) }
        }
    }

    private func test(_ ink: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(ink).frame(width: 4, height: 4).accessibilityHidden(true)
            JargonText(term: .testWeek, label: "Test week", font: BLFont.caption, ink: ink)
        }
    }

    private func recovery(_ ink: Color) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 1).fill(ink).frame(width: 8, height: 6).accessibilityHidden(true)
            JargonText(term: .recoveryWeek, label: "Recovery week", font: BLFont.caption, ink: ink)
        }
    }
}

/// The parts of the plan in plain words: each phase, how long it is and what it is for. Each name opens its explanation.
struct PhaseSheet: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BL.Space.xl) {
                VStack(alignment: .leading, spacing: BL.Space.s) {
                    Text("The shape of your plan").font(BLFont.title).foregroundStyle(BL.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(SeasonPosition.subtitle + ", the \(SeasonPosition.current.phase.rawValue) phase.")
                        .font(BLFont.body).foregroundStyle(BL.textPrimary)
                }
                RowGroup {
                    ForEach(Demo.phases, id: \.0) { phase, weeks in
                        VStack(alignment: .leading, spacing: BL.Space.xs) {
                            JargonText(term: phase.glossaryTerm, label: phase.displayName, font: BLFont.bodyEmphasis)
                            Text("\(weeks == 1 ? "1 week" : "\(weeks) weeks"), \(phase.plainLine)")
                                .font(BLFont.body)
                                .foregroundStyle(BL.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                SeasonBandNotes()
            }
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.xxl)
            .padding(.bottom, BL.Space.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(BL.background.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

/// The season card from before the redesign, now a plate: the phase, where you are in it, the days to the race
/// and the season band. The Week screen draws it until it has its own slim plate.
@available(*, deprecated, message: "Compose a Plate with SeasonBand")
struct ArcBar: View {
    var body: some View {
        let position = SeasonPosition.current
        Plate {
            VStack(alignment: .leading, spacing: BL.Space.l) {
                HStack(alignment: .top, spacing: BL.Space.m) {
                    VStack(alignment: .leading, spacing: BL.Space.xs) {
                        JargonText(term: position.phase.glossaryTerm, font: BLFont.headline, ink: BL.onPlate)
                        Text(SeasonPosition.subtitle).font(BLFont.secondary).foregroundStyle(BL.onPlateSecondary)
                        if let note = SeasonPosition.note {
                            JargonText(term: note.term, label: note.label, font: BLFont.secondary, ink: BL.onPlateSecondary)
                        }
                    }
                    Spacer(minLength: 0)
                    if Demo.hasRace {
                        VStack(alignment: .trailing, spacing: 0) {
                            Text("\(Demo.daysToRace)").font(BLFont.numeralM).foregroundStyle(BL.onPlate)
                            Text(Demo.daysToRace == 1 ? "day to race" : "days to race").font(BLFont.label).foregroundStyle(BL.onPlateSecondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(Demo.daysToRace) \(Demo.daysToRace == 1 ? "day" : "days") to race")
                    }
                }
                SeasonBand()
            }
        }
    }
}

// MARK: Step row

struct StepRow: View {
    var number: Int
    var step: PlanStep
    var indented = false
    @ScaledMetric(relativeTo: .footnote) private var numberWidth: CGFloat = 18
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: BL.Space.m) {
            Text("\(number)").font(BLFont.caption.monospacedDigit()).foregroundStyle(BL.textSecondary)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: numberWidth, alignment: .trailing)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.name).font(BLFont.body).foregroundStyle(step.kind == .recovery ? BL.textSecondary : BL.textPrimary)
                Text(step.distance ?? duration(step.seconds)).font(BLFont.secondary.monospacedDigit()).foregroundStyle(BL.textSecondary)
            }
            Spacer(minLength: BL.Space.s)
            if let t = step.target {
                // Numerals are never sport-coloured: the sport belongs to the chart and the glyph.
                TargetText(raw: t, ink: step.kind == .recovery ? BL.textSecondary : BL.textPrimary)
                    .multilineTextAlignment(.trailing)
            }
        }
        .padding(.leading, indented ? BL.Space.m : 0)
        .frame(minHeight: 48)
        .accessibilityElement(children: .combine)
    }
}

/// A target such as "205 to 220 watts" or "1:52 per 100 m": the numerals in the row numeral, the trailing unit small,
/// the same numeral-and-small-unit shape the Readouts use. Words such as "easy" stay plain.
struct TargetText: View {
    var raw: String
    var ink: Color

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

    /// Units as VoiceOver should say them.
    private var spoken: String {
        raw.replacingOccurrences(of: " per 100 m", with: " per 100 meters")
            .replacingOccurrences(of: " per km", with: " per kilometer")
    }

    var body: some View {
        Group {
            if let s = split {
                Text("\(Text(s.value).font(BLFont.rowNumeral)) \(Text(s.unit).font(BLFont.unit))")
            } else {
                Text(raw).font(BLFont.bodyEmphasis)
            }
        }
        .foregroundStyle(ink)
        .accessibilityLabel(spoken)
    }
}

/// Times with their unit, never a bare "1:45": "15 s", "40 min", "1 min 45 s", "1 h 10 min".
func duration(_ s: TimeInterval) -> String {
    let total = max(0, Int(s.rounded()))
    let h = total / 3600, m = total % 3600 / 60, sec = total % 60
    if h > 0 { return m == 0 ? "\(h) h" : "\(h) h \(m) min" }
    if m == 0 { return "\(sec) s" }
    return sec == 0 ? "\(m) min" : "\(m) min \(sec) s"
}

// MARK: Checklist row

struct ChecklistRow: View {
    var text: String
    @Binding var done: Bool
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 22
    var body: some View {
        Button {
            done.toggle()
        } label: {
            HStack(spacing: BL.Space.m) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: markSize, weight: .semibold))
                    .foregroundStyle(done ? BL.accent : BL.textSecondary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            // 12 pt above and below, so two lines of text never touch a divider.
            .padding(.vertical, BL.Space.rowV)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(weight: .light), trigger: done)
        .accessibilityAddTraits(.isToggle)
        .accessibilityValue(done ? Text("Checked") : Text("Not checked"))
    }
}

// MARK: Watch card: what the watch will actually show (Apple Watch only)

struct WatchCard: View {
    var line: String
    var body: some View {
        DeviceNote(symbol: "applewatch", text: line)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("On your watch. \(line)")
    }
}

/// A device glyph beside one plain paragraph, on a group.
private struct DeviceNote: View {
    var symbol: String
    var text: String
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28
    var body: some View {
        HStack(alignment: .top, spacing: BL.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(BL.textPrimary)
                .frame(width: glyphWidth)
                .accessibilityHidden(true)
            Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .group()
    }
}

// MARK: Follow card: how the athlete follows a session when there is no Apple Watch

struct FollowCard: View {
    var tracker: DeviceChoice

    /// One plain paragraph per way of tracking. No watch means no "Send to watch" anywhere; the phone guides the session.
    static func copy(for tracker: DeviceChoice) -> String {
        switch tracker {
        case .whoop:
            return "This app guides the session with voice cues on your phone. Your WHOOP keeps recording on its own. TriSpike reads your sleep and recovery from it through Apple Health, never your workout."
        case .oura:
            return "This app guides the session with voice cues on your phone. Your Oura ring keeps recording on its own."
        case .garmin:
            return "This app guides the session with voice cues on your phone. Start your recording on your Garmin as usual."
        case .otherWatch:
            return "This app guides the session with voice cues on your phone. Start your recording on your own device as usual."
        case .phoneOnly:
            return "Voice cues on your phone. No gear needed."
        case .appleWatch:
            return "Send this session to your watch, or follow it on your phone with voice cues."
        }
    }

    /// A short version for tight places, such as under the Start button.
    static func short(for tracker: DeviceChoice) -> String {
        switch tracker {
        case .whoop: return "Voice cues on your phone guide the session. Your WHOOP keeps recording on its own. Sleep and recovery come in through Apple Health."
        case .oura: return "Voice cues on your phone guide the session. Your Oura ring keeps recording on its own."
        case .garmin, .otherWatch: return "Voice cues on your phone guide the session. Your watch keeps recording on its own."
        case .phoneOnly: return "Voice cues on your phone. No gear needed."
        case .appleWatch: return "Follow it on your phone with voice cues, or send it to your watch."
        }
    }

    var body: some View {
        DeviceNote(symbol: tracker.symbol, text: Self.copy(for: tracker))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("How you will follow this. \(Self.copy(for: tracker))")
    }
}

// MARK: Names from before the redesign

/// The old section kicker. It now draws a `SectionHeading`.
@available(*, deprecated, renamed: "SectionHeading")
struct SectionLabel: View {
    var text: String
    var trailing: String? = nil
    var body: some View { SectionHeading(text: text, trailing: trailing) }
}

/// The old sport chip. It now draws a `SportDisc` with the sport word beside it.
@available(*, deprecated, message: "Use SportDisc")
struct SportChip: View {
    var sport: Sport
    var second: Sport? = nil
    @Environment(\.onPlate) private var onPlate
    private var word: String { second.map { "\(sport.word) then \($0.word.lowercased())" } ?? sport.word }
    var body: some View {
        HStack(spacing: BL.Space.s) {
            SportDisc(sport: sport, second: second)
            Text(word).font(BLFont.secondary).foregroundStyle(onPlate ? BL.onPlateSecondary : BL.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(word)
    }
}

/// The old trimmed glossary link. `JargonText` now sits at the height of its own text, so this only forwards to it.
@available(*, deprecated, renamed: "JargonText")
struct CompactJargon: View {
    var term: Term
    var label: String? = nil
    var font: Font = BLFont.label
    var ink: Color = BL.textSecondary
    var textHeight: CGFloat = 18
    var body: some View { JargonText(term: term, label: label, font: font, ink: ink) }
}
