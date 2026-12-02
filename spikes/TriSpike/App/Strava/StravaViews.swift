import SwiftUI

/// Plain words about what the optional Strava link does. One place, so the screens and the tests read the same text.
enum StravaCopy {
    static let optional = "Strava is optional. TriSpike works the same without it, and nothing is sent unless you tap Share to Strava on a finished session."
    static let sent = "What is sent to Strava: the session name, the sport, when it started and how long it lasted. Nothing else. No heart rate, no sleep or health data and no location."
    static let permission = "TriSpike asks Strava for permission to add activities to your account. It only adds the workouts you choose to share."
    static let helper = "Sign in goes through a small TriSpike helper server, so the app never holds Strava's keys. The helper only passes your sign in and your workouts on to Strava."
    static let disconnect = "Disconnect asks Strava to end TriSpike's access and deletes the connection from this phone. If the request could not be sent, open Strava, then Settings, then My Apps, and remove TriSpike there."
    static let disconnectFailed = "The connection is deleted from this phone, but Strava could not be reached. To finish, open Strava, then Settings, then My Apps, and remove TriSpike."
    static var all: [String] { [optional, sent, permission, helper, disconnect, disconnectFailed] }
}

/// What the app says about privacy, and what changes when the optional Strava link is on.
enum PrivacyCopy {
    static func connectionsIntro(stravaEnabled: Bool) -> String {
        let base = "Your devices read to TriSpike through Apple Health, and that data stays on your phone. TriSpike has no account, no ads and no analytics."
        return stravaEnabled
            ? base + " The only thing that can leave your phone is a workout you choose to share to Strava."
            : base + " Nothing leaves your phone."
    }
    static let health = "Apple Health data is never sent to TriSpike servers. TriSpike does not collect it."
}

/// You, Connections: the Strava section of the list. Status first, then how it works behind a disclosure, then the
/// one action. Hidden when the proxy address is empty. Place it directly inside a `List`.
struct StravaCard: View {
    @ObservedObject var strava: StravaClient = .shared
    @State private var confirmDisconnect = false
    @State private var showsHow = false
    @State private var disconnects = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if strava.isEnabled {
            Section {
                statusRow.settingsRow()
                    .sensoryFeedback(.warning, trigger: disconnects)
                    .sensoryFeedback(trigger: strava.isConnected) { _, connected in connected ? .success : nil }
                    .sensoryFeedback(trigger: strava.problem?.message) { _, message in message == nil ? nil : .error }
                    .confirmationDialog("Disconnect Strava?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
                        Button("Disconnect", role: .destructive) {
                            disconnects += 1
                            Task { await strava.disconnect() }
                        }
                        Button("Keep it connected", role: .cancel) {}
                    } message: {
                        Text("TriSpike asks Strava to end its access and deletes the connection from this phone. Workouts already on Strava stay there.")
                    }
                if let p = strava.problem { problemRow(p.message) }
                if strava.lastDisconnectRevoked == false, !strava.isConnected { problemRow(StravaCopy.disconnectFailed) }
                DisclosureGroup(isExpanded: Binding(
                    get: { showsHow },
                    set: { open in withAnimation(Motion(reduce: reduceMotion).layout) { showsHow = open } })) {
                    VStack(alignment: .leading, spacing: BL.Space.m) {
                        ForEach(howLines, id: \.self) { line in
                            Text(line).font(BLFont.body).foregroundStyle(BL.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .transition(.opacity)
                } label: {
                    // Starts at the text edge of the rows above, which carry a glyph.
                    Text("How this works").padding(.leading, glyphWidth + BL.Space.m)
                }
                .font(BLFont.body)
                .foregroundStyle(BL.textPrimary)
                .tint(BL.textSecondary)
                .settingsRow()
                if strava.isConnected {
                    Button(role: .destructive) { confirmDisconnect = true } label: {
                        SettingRow(symbol: "xmark.circle", title: "Disconnect Strava", mark: .none, ink: BL.destructive)
                    }
                    .settingsRow()
                }
            } header: {
                ListHeading("Strava (optional)")
            } footer: {
                if strava.isConnected { ListFooter(StravaCopy.sent) }
            }
            if !strava.isConnected {
                Section {
                    Button { Task { await strava.connect() } } label: { Label("Connect Strava", systemImage: "link") }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(strava.state == .connecting)
                        .bareRow()
                } footer: {
                    ListFooter(StravaCopy.sent)
                }
                .listSectionSpacing(BL.Space.l)
            }
        }
    }

    /// Everything the card says beyond what is sent, in the order it was always written.
    private var howLines: [String] {
        var lines = [StravaCopy.optional, StravaCopy.permission, StravaCopy.helper]
        if strava.isConnected { lines.append(StravaCopy.disconnect) }
        return lines
    }

    /// The section already says Strava, so the row says only the state, with its mark.
    private var statusRow: some View {
        HStack(spacing: BL.Space.m) {
            Image(systemName: strava.isConnected ? "checkmark.circle.fill" : "minus.circle")
                .font(.system(size: glyphSize, weight: .semibold))
                .foregroundStyle(strava.isConnected ? BL.success : BL.textSecondary)
                .frame(width: glyphWidth)
                .accessibilityHidden(true)
            Text(statusText).font(BLFont.body).foregroundStyle(BL.textPrimary)
                .contentTransition(.opacity)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Strava, \(statusText)")
    }

    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28

    private func problemRow(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(BLFont.secondary).foregroundStyle(BL.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .settingsRow()
    }

    private var statusText: String {
        switch strava.state {
        case .off, .disconnected: "Not connected"
        case .connecting: "Connecting"
        case .connected(let name): name.map { "Connected as \($0)" } ?? "Connected"
        }
    }
}

/// After a finished session: share it to Strava. Hidden when the feature is off. Waiting, sending and shared take
/// the same height, so nothing under the button moves when the state changes.
struct StravaShareButton: View {
    var upload: StravaUpload
    @ObservedObject var strava: StravaClient = .shared
    @State private var shared = false
    @State private var failures = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isShared: Bool { shared || strava.hasShared(upload) }
    private var isBusy: Bool { strava.isUploading || strava.state == .connecting }

    var body: some View {
        if strava.isEnabled {
            VStack(alignment: .leading, spacing: BL.Space.s) {
                ZStack {
                    if isShared {
                        Label("Shared to Strava", systemImage: "checkmark.circle.fill")
                            .font(BLFont.bodyEmphasis).foregroundStyle(BL.success)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .transition(.opacity)
                    } else {
                        Button { Task { await send() } } label: {
                            HStack(spacing: BL.Space.s) {
                                if isBusy {
                                    ProgressView().tint(BL.textPrimary)
                                } else {
                                    Image(systemName: "square.and.arrow.up").accessibilityHidden(true)
                                }
                                Text(strava.isConnected ? "Share to Strava" : "Connect Strava and share")
                            }
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(isBusy)
                        .transition(.opacity)
                    }
                }
                .frame(minHeight: 52)
                .animation(Motion(reduce: reduceMotion).layout, value: isShared)
                .animation(Motion(reduce: reduceMotion).quick, value: isBusy)
                if !isShared {
                    Text(StravaCopy.sent).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let p = strava.problem {
                    Label(p.message, systemImage: "exclamationmark.circle")
                        .font(BLFont.caption).foregroundStyle(BL.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .onAppear { strava.clearProblem() }
            .sensoryFeedback(.success, trigger: shared) { _, now in now }
            .sensoryFeedback(.error, trigger: failures)
        }
    }

    private func send() async {
        if !strava.isConnected {
            guard await strava.connect() else { failures += 1; return }
        }
        shared = await strava.upload(upload)
        if !shared { failures += 1 }
    }
}
