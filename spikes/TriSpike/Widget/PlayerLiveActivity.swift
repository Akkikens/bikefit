import ActivityKit
import SwiftUI
import WidgetKit

@main
struct TriSpikeWidgetBundle: WidgetBundle {
    var body: some Widget {
        PlayerLiveActivity()
    }
}

/// The player's colours, copied from the Voltage dark palette (App/Design/Tokens.swift). The widget is its own
/// target and cannot read the app's tokens, and the Lock Screen is always dark here, like the player itself.
private enum Ink {
    static let primary = Color(hex: 0xF4F6FA)
    static let secondary = Color(hex: 0xA0A8B8)
    static let signal = Color(hex: 0xC8FF00)

    static func ink(_ sport: String) -> Color {
        switch sport {
        case "swim": Color(hex: 0x5CC8FF)
        case "bike": Color(hex: 0xFF9A3D)
        default: Color(hex: 0xFF6BA3)
        }
    }

    static func fill(_ sport: String) -> Color {
        switch sport {
        case "swim": Color(hex: 0x2DB4FF)
        case "bike": Color(hex: 0xFF8A1F)
        default: Color(hex: 0xFF3D86)
        }
    }

    static func symbol(_ sport: String) -> String {
        switch sport {
        case "swim": "figure.pool.swim"
        case "bike": "figure.outdoor.cycle"
        default: "figure.run"
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

private typealias LiveState = PlayerActivityAttributes.ContentState

/// The time left in the step, counted by the system. It stands still while the session is paused.
private struct StepTimer: View {
    var state: LiveState
    var body: some View {
        Text(timerInterval: state.countdown, pauseTime: state.isPaused ? state.pausedAt : nil, countsDown: true)
            .monospacedDigit()
    }
}

private func place(_ state: LiveState) -> String { "Step \(state.stepIndex + 1) of \(state.stepCount)" }

/// The Lock Screen banner: what to do now, how long is left, and what comes next.
private struct LockScreenView: View {
    var state: LiveState
    var sessionName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: Ink.symbol(state.sportRaw))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Ink.ink(state.sportRaw))
                    .accessibilityHidden(true)
                Text(state.stepName)
                    .font(.headline)
                    .foregroundStyle(Ink.primary)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(state.repLabel.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? place(state))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(1)
                    .accessibilityLabel(place(state))
            }
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                StepTimer(state: state)
                    .font(.system(size: 44, weight: .heavy).width(.compressed))
                    .foregroundStyle(state.isPaused ? Ink.secondary : Ink.primary)
                    .lineLimit(1)
                    .fixedSize()
                if state.isPaused {
                    Text("Paused")
                        .font(.headline)
                        .foregroundStyle(Ink.signal)
                } else if let target = state.target {
                    Text(target)
                        .font(.headline)
                        .monospacedDigit()
                        // Targets are never sport-coloured; the sport is the glyph and the bar.
                        .foregroundStyle(Ink.primary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.2))
                    Capsule().fill(Ink.fill(state.sportRaw))
                        .frame(width: max(4, geo.size.width * min(1, max(0, state.progress))))
                }
            }
            .frame(height: 4)
            .accessibilityHidden(true)
            Text(state.nextName.map { "Next: \($0)" } ?? "Last step of \(sessionName)")
                .font(.caption)
                .foregroundStyle(Ink.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }
}

struct PlayerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PlayerActivityAttributes.self) { context in
            LockScreenView(state: context.state, sessionName: context.attributes.sessionName)
                .activityBackgroundTint(.black)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label {
                        Text(state.stepName).lineLimit(1)
                    } icon: {
                        Image(systemName: Ink.symbol(state.sportRaw)).foregroundStyle(Ink.ink(state.sportRaw))
                    }
                    .font(.headline)
                    .accessibilityLabel("\(state.stepName), \(place(state))")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StepTimer(state: state)
                        .font(.system(size: 28, weight: .heavy).width(.compressed))
                        .foregroundStyle(state.isPaused ? Ink.secondary : Ink.primary)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 88, alignment: .trailing)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(alignment: .firstTextBaseline) {
                        if state.isPaused {
                            Text("Paused").foregroundStyle(Ink.signal)
                        } else if let target = state.target {
                            Text(target).monospacedDigit().foregroundStyle(Ink.primary)
                        }
                        Spacer(minLength: 8)
                        if let next = state.nextName {
                            Text("Next: \(next)").foregroundStyle(Ink.secondary).lineLimit(1)
                        }
                    }
                    .font(.subheadline)
                }
            } compactLeading: {
                Image(systemName: Ink.symbol(state.sportRaw))
                    .foregroundStyle(Ink.ink(state.sportRaw))
                    .accessibilityLabel(place(state))
            } compactTrailing: {
                StepTimer(state: state)
                    .foregroundStyle(state.isPaused ? Ink.secondary : Ink.primary)
                    .frame(maxWidth: 48)
            } minimal: {
                Image(systemName: Ink.symbol(state.sportRaw))
                    .foregroundStyle(Ink.ink(state.sportRaw))
                    .accessibilityLabel(place(state))
            }
        }
    }
}
