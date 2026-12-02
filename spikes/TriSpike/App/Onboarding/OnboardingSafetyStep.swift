import SwiftUI

/// The safety note (annex K string 1, verbatim). It is the last block of Your plan, right above the button in the
/// flow's bottom bar. It reports when its last line has come on screen, and only then does that button become
/// "I understand, start training", the tap that confirms it.
struct OnboardingSafetyStep: View {
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 22
    @State private var endShown = false

    /// The end of the note, for bringing it on screen.
    static let endAnchor = "safety-note-end"

    /// Annex K, Safety.strings entry 1. Do not rephrase without updating the annex and the scan test.
    static let acknowledgement = "TriSpike builds training plans for sport. It is not medical advice. Check with a doctor before starting a new training program, especially if you have a heart condition, are pregnant, or are returning from injury. Stop training and seek help if you feel chest pain, dizziness or shortness of breath."

    /// `acknowledgement` split at its sentences into three short lines. Joined with a space they are the annex string again.
    static var lines: [String] {
        let sentences = acknowledgement.components(separatedBy: ". ").enumerated().map { i, part in
            part.hasSuffix(".") ? part : part + "."
        }
        guard sentences.count >= 4 else { return [acknowledgement] }
        return [sentences[0] + " " + sentences[1], sentences[2], sentences[3]]
    }

    var body: some View {
        OBSection(heading: "A note on safety") {
            HStack(alignment: .top, spacing: BL.Space.m) {
                Image(systemName: "heart.text.square")
                    .font(.system(size: glyphSize, weight: .semibold))
                    .foregroundStyle(BL.textPrimary)
                    .accessibilityHidden(true)
                // The same words as the annex string, one sentence group per line so it reads in short pieces.
                VStack(alignment: .leading, spacing: BL.Space.m) {
                    ForEach(Self.lines, id: \.self) { line in
                        Text(line)
                            .font(BLFont.body)
                            .foregroundStyle(BL.textPrimary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            .group()
            // A marker under the last line: when it is on screen, the whole note has been scrolled to.
            Color.clear
                .frame(height: 1)
                .id(Self.endAnchor)
                .onScrollVisibilityChange(threshold: 0.9) { visible in
                    if visible { endShown = true }
                }
                .accessibilityHidden(true)
        }
        .preference(key: SafetyNoteShownKey.self, value: endShown)
    }
}
