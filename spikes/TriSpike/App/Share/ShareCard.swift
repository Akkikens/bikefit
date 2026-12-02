import SwiftUI
import UIKit

/// Everything printed on a share card. Built only from what the athlete already sees on screen, so a card can never
/// carry more than the app shows: no heart rate, sleep, health data, location, devices or account names.
struct ShareCardData: Equatable {
    enum Style: String, CaseIterable { case light, dark }

    struct Row: Equatable, Identifiable {
        var label: String
        var value: String
        var id: String { label }
    }

    var symbol: String
    var kicker: String
    var headline: String
    var bigValue: String
    var bigUnit: String
    var rows: [Row]
    var footer: String?
    var dateText: String

    /// The wordmark: text only, original.
    static let wordmark = "TriSpike"

    /// Every string on the card, for tests and for the accessibility label.
    var allText: [String] {
        [Self.wordmark, kicker, headline, bigValue, bigUnit] + rows.flatMap { [$0.label, $0.value] } + (footer.map { [$0] } ?? []) + [dateText]
    }

    var accessibilityLabel: String {
        var parts = ["TriSpike", kicker, headline, "\(bigValue) \(bigUnit)"]
        parts += rows.map { "\($0.label) \($0.value)" }
        if let footer { parts.append(footer) }
        return parts.joined(separator: ". ")
    }

    var shareTitle: String { headline }
}

enum ShareCards {
    /// The card for a finished session.
    /// - Parameters:
    ///   - distanceMeters: the session's planned distance, offered only for a swim finished in full.
    ///   - target: the session's headline target, offered only when it rests on a tested or typed number.
    static func session(
        name: String, sport: Sport, brickSecond: Sport?, minutes: Int, finishedInFull: Bool,
        distanceMeters: Int?, target: (value: String, unit: String)?, targetEstimated: Bool,
        weekDoneMinutes: Int, weekDoneSessions: Int, weekLabel: String, date: Date
    ) -> ShareCardData {
        var rows: [ShareCardData.Row] = []
        if finishedInFull, let m = distanceMeters, m > 0 {
            rows.append(.init(label: "Planned distance", value: "\(m) m"))
        }
        if let target, !targetEstimated, let label = targetLabel(unit: target.unit) {
            rows.append(.init(label: label, value: "\(target.value) \(target.unit)"))
        }
        rows.append(.init(label: "This week", value: "\(weekDoneSessions) \(weekDoneSessions == 1 ? "session" : "sessions"), \(OBFormat.duration(minutes: weekDoneMinutes))"))
        let kicker = brickSecond.map { "\(sport.word) then \($0.word.lowercased())" } ?? sport.word
        return ShareCardData(
            symbol: sport.symbol(), kicker: kicker, headline: name, bigValue: "\(max(minutes, 1))", bigUnit: "min",
            rows: rows, footer: finishedInFull ? weekLabel : "Ended early, and that counts. \(weekLabel)",
            dateText: date.formatted(.dateTime.weekday(.wide).month(.wide).day()))
    }

    private static func targetLabel(unit: String) -> String? {
        switch unit {
        case "per km", "per 100 m": return "Target pace"
        case "watts": return "Target power"
        default: return nil
        }
    }

    /// The card for the race: what it is, how far away, and the legs.
    static func race(
        name: String, race: RaceChoice, hasRace: Bool, daysToRace: Int, raceDate: Date,
        estimatedFinish: TimeInterval?, weekLabel: String
    ) -> ShareCardData {
        var rows: [ShareCardData.Row] = [
            .init(label: "Swim", value: "\(race.swimMeters) m"),
            .init(label: "Bike", value: "\(race.bikeKm) km"),
            .init(label: "Run", value: race.runKm == race.runKm.rounded() ? "\(Int(race.runKm)) km" : "\(race.runKm) km"),
        ]
        if let finish = estimatedFinish, finish > 0 {
            rows.append(.init(label: "Estimated finish", value: duration(finish)))
        }
        let big: (String, String)
        let date: String
        if hasRace && daysToRace > 0 {
            big = ("\(daysToRace)", daysToRace == 1 ? "day to go" : "days to go")
            date = raceDate.formatted(.dateTime.weekday(.wide).month(.wide).day())
        } else if hasRace {
            big = ("Race", "day")
            date = raceDate.formatted(.dateTime.weekday(.wide).month(.wide).day())
        } else {
            big = (race.title, "triathlon")
            date = "Training for it"
        }
        return ShareCardData(
            symbol: "flag.checkered", kicker: "Triathlon", headline: name, bigValue: big.0, bigUnit: big.1,
            rows: rows, footer: weekLabel, dateText: date)
    }
}

/// The card itself, drawn at a fixed 360 by 450 points. It is the plate: an ink ground with its own colours (Voltage
/// dark), so the picture looks the same in any theme. `style` picks the ground the way the plate does: ink beside a
/// light screen, the raised dark beside a dark one, so the preview never melts into the canvas.
struct ShareCardView: View {
    var data: ShareCardData
    var style: ShareCardData.Style

    static let size = CGSize(width: 360, height: 450)

    // Fixed values copied from the Voltage dark palette. A picture that leaves the phone does not follow the theme.
    private var ground: Color { Color(hex: style == .dark ? 0x20232B : 0x0B0C10) }
    private let ink = Color(hex: 0xF4F6FA)
    private let quiet = Color(hex: 0xA0A8B8)
    private var line: Color { Color(hex: style == .dark ? 0x3A3F4C : 0x2E323D) }
    private let signal = Color(hex: 0xC8FF00)

    /// The card's sport colour, from its symbol. The race card has none and stays in ink.
    private var sportInk: Color {
        switch data.symbol {
        case Sport.swim.symbol(), Sport.swim.symbol(openWater: true): Color(hex: 0x5CC8FF)
        case Sport.bike.symbol(), Sport.bike.symbol(indoor: true): Color(hex: 0xFF9A3D)
        case Sport.run.symbol(): Color(hex: 0xFF6BA3)
        default: ink
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 8) {
                // The one lime mark: the live dot beside the name.
                Circle().fill(signal).frame(width: 8, height: 8)
                Text(ShareCardData.wordmark)
                    .font(.system(size: 17, weight: .bold).width(.expanded))
                    .foregroundStyle(ink)
                Spacer()
                Text(data.dateText)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(quiet)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: data.symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(sportInk)
                Text(data.kicker)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(sportInk)
            }
            .padding(.top, 34)
            Text(data.headline)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .padding(.top, 6)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(data.bigValue)
                    .font(.system(size: 84, weight: .heavy).width(.expanded).monospacedDigit())
                    .tracking(-1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(ink)
                Text(data.bigUnit)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(quiet)
            }
            .padding(.top, 10)

            VStack(spacing: 0) {
                ForEach(data.rows) { row in
                    Rectangle().fill(line).frame(height: 1)
                    HStack(alignment: .firstTextBaseline) {
                        Text(row.label).font(.system(size: 14)).foregroundStyle(quiet)
                        Spacer(minLength: 12)
                        Text(row.value).font(.system(size: 15, weight: .semibold).monospacedDigit()).foregroundStyle(ink)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, 9)
                }
            }
            .padding(.top, 12)

            Spacer(minLength: 8)
            if let footer = data.footer {
                Text(footer).font(.system(size: 13)).foregroundStyle(quiet).lineLimit(2)
            }
        }
        .padding(26)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .background(ground)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(data.accessibilityLabel)
    }
}

/// Draws a card to a picture on the phone. No network, no files.
@MainActor
enum ShareCardRenderer {
    /// 3 times the point size: 1080 by 1350 pixels.
    static func image(_ data: ShareCardData, style: ShareCardData.Style) -> UIImage? {
        let renderer = ImageRenderer(content: ShareCardView(data: data, style: style))
        renderer.proposedSize = ProposedViewSize(ShareCardView.size)
        renderer.scale = 3
        return renderer.uiImage
    }
}

/// A preview of the card and a system share button. The picture is drawn when the view appears and again if the
/// card or the phone's light or dark setting changes. It never leaves the phone unless the athlete picks a place to send it.
struct ShareCardButton: View {
    var data: ShareCardData
    var title = "Share card"
    @Environment(\.colorScheme) private var scheme
    @State private var image: UIImage?

    private var style: ShareCardData.Style { scheme == .dark ? .dark : .light }

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.m) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 280)
                    .clipShape(RoundedRectangle(cornerRadius: BL.Radius.group, style: .continuous))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(data.accessibilityLabel)
                ShareLink(item: Image(uiImage: image), preview: SharePreview(data.shareTitle, image: Image(uiImage: image))) {
                    Label(title, systemImage: "square.and.arrow.up")
                }
                .buttonStyle(SecondaryButtonStyle())
                Text("A picture made on your phone. It shows only what is on this card.")
                    .font(BLFont.caption).foregroundStyle(BL.textSecondary)
            }
        }
        .task(id: "\(data.accessibilityLabel)|\(style.rawValue)|\(Theme.active.rawValue)") {
            image = ShareCardRenderer.image(data, style: style)
        }
    }
}
