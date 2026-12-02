import SwiftUI

/// "What to expect on race day": a plain walk through the race for people who have never done one, then a gear
/// list split into what you need and what is nice to have. Reading text on the canvas; only the gear lists, which
/// you tick, sit on a surface. Ticks survive relaunch.
struct RaceGuideView: View {
    var race: RaceChoice
    @AppStorage("race.gear.checked") private var checkedRaw = ""
    @ScaledMetric(relativeTo: .body) private var markSize: CGFloat = 22

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                Text("A first timer's guide to \(race.title.lowercased()) race day. Nothing here is a rule you must pass. It is what usually happens, so nothing surprises you.")
                    .font(BLFont.body).foregroundStyle(BL.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(RaceDayGuide.sections(for: race)) { section in
                    reading(section)
                }

                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    SectionHeading("Gear: what you need")
                    Text(RaceDayGuide.gearIntro)
                        .font(BLFont.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, BL.Space.xs)
                    gearList("Need", RaceDayGuide.requiredGear)
                }
                VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                    SectionHeading("Gear: nice to have")
                    gearList("Nice", RaceDayGuide.niceToHaveGear)
                }
            }
            .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.s)
            .padding(.bottom, BL.Space.xl)
        }
        .background(BL.background.ignoresSafeArea())
        .navigationTitle("What to expect")
        .toolbarTitleDisplayMode(.inline)
    }

    /// One part of the day: a heading, then its paragraphs.
    private func reading(_ s: RaceDayGuide.Section) -> some View {
        VStack(alignment: .leading, spacing: BL.Space.headingGap) {
            SectionHeading(s.title)
            VStack(alignment: .leading, spacing: BL.Space.m) {
                ForEach(s.lines, id: \.self) { line in
                    Text(line).font(BLFont.body).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let term = s.term {
                    JargonText(term: term, label: s.termLabel, font: BLFont.body)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Gear

    private var checkedKeys: Set<String> { Set(checkedRaw.split(separator: "\n").map(String.init)) }

    private func key(_ list: String, _ item: String) -> String { list + "\u{1F}" + item }

    private func gearList(_ list: String, _ items: [RaceDayGuide.Gear]) -> some View {
        // The check mark is drawn a fifth wider than its point size.
        let textEdge = markSize * 1.2 + BL.Space.m
        return RowGroup(dividerInset: BL.Space.rowH + textEdge, padded: false) {
            ForEach(items) { item in
                VStack(alignment: .leading, spacing: 0) {
                    ChecklistRow(text: item.name, done: Binding(
                        get: { checkedKeys.contains(key(list, item.name)) },
                        set: { on in
                            var keys = checkedKeys
                            if on { keys.insert(key(list, item.name)) } else { keys.remove(key(list, item.name)) }
                            checkedRaw = keys.sorted().joined(separator: "\n")
                        }))
                    if let note = item.note {
                        Text(note).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, textEdge)
                            .padding(.top, -BL.Space.xs)
                            .padding(.bottom, BL.Space.rowV)
                    }
                }
                .padding(.horizontal, BL.Space.rowH)
            }
        }
    }
}
