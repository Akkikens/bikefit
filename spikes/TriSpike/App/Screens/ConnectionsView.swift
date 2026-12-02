import SwiftUI
import BricklinePlanKit

/// You, then Connections: every device, whether it is on, what state it is in and what it is used for.
/// Recovery data comes from Apple Health and stays on the phone.
struct ConnectionsView: View {
    @ObservedObject private var setup = UserSetup.shared
    @ObservedObject private var readiness = ReadinessCoordinator.shared
    @ObservedObject private var engine = EngineAdapter.shared
    @ObservedObject private var strava = StravaClient.shared
    /// The device whose change would restart the learning period, waiting for a yes.
    @State private var pending: DeviceChoice?
    @State private var toggles = 0
    @State private var restarts = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rows: [DeviceChoice: ReadinessPlainCopy.SourceRow] {
        let calendar = EngineBuilder.calendar()
        let list = ReadinessPlainCopy.sourceRows(
            data: setup.data, assessment: engine.model.readiness, nights: readiness.nights,
            today: Demo.today, calendar: calendar)
        return Dictionary(uniqueKeysWithValues: list.map { ($0.device, $0) })
    }

    var body: some View {
        ScrollViewReader { proxy in
        List {
            devicesSection
            if setup.data.readinessSources.count > 1 { recoverySection }
            if setup.data.hasRecoverySource { healthSection }
            StravaCard()
            Section {
            } footer: {
                ListFooter(PrivacyCopy.connectionsIntro(stravaEnabled: strava.isEnabled)).id("end")
            }
        }
        .settingsList()
        // Screenshot runs: -shotScroll opens the list at its end.
        .task {
            guard ShotScroll.requested != nil else { return }
            await ScrollMemory.settle()
            withAnimation(ScrollMemory.glide) { proxy.scrollTo("end", anchor: .bottom) }
        }
        }
        .navigationTitle("Connections")
        .navigationBarTitleDisplayMode(.inline)
        .task { await readiness.refreshAndSync() }
        .sensoryFeedback(.selection, trigger: toggles)
        .sensoryFeedback(.warning, trigger: restarts)
        .confirmationDialog(
            pending.map { setup.data.devices.contains($0) ? "Turn off \($0.title)?" : "Turn on \($0.title)?" } ?? "",
            isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
            titleVisibility: .visible, presenting: pending
        ) { device in
            Button(setup.data.devices.contains(device) ? "Turn off \(device.title)" : "Turn on \(device.title)",
                   role: setup.data.devices.contains(device) ? .destructive : nil) {
                restarts += 1
                change(device)
            }
            Button("Keep my devices", role: .cancel) {}
        } message: { _ in
            Text("Changing the device restarts the 14 night learning period.")
        }
    }

    // MARK: Devices

    private var devicesSection: some View {
        let states = rows
        return Section {
            ForEach(DeviceSelection.displayOrder) { device in
                DeviceRow(
                    device: device,
                    isOn: Binding(get: { setup.data.devices.contains(device) }, set: { _ in ask(device) }),
                    row: states[device])
                    .settingsRow()
            }
        } footer: {
            // No heading: the screen is the list of devices, and the bar already says Connections.
            ListFooter("Choosing Just my phone turns the other devices off. Turning off every device goes back to Just my phone.")
        }
    }

    /// A change that moves the device in use restarts its learning period, so it asks first. Any other change is direct.
    private func ask(_ device: DeviceChoice) {
        var next = setup.data
        next.devices = DeviceSelection.toggled(device, in: next.devices)
        guard next.devices != setup.data.devices else { return }
        let inUse = setup.data.recoveryOrder.first
        if inUse != nil, inUse != next.recoveryOrder.first {
            pending = device
        } else {
            toggles += 1
            change(device)
        }
    }

    private func change(_ device: DeviceChoice) {
        let old = setup.data
        withAnimation(Motion(reduce: reduceMotion).layout) {
            setup.toggleDevice(device)
        }
        readiness.devicesChanged(from: old, to: setup.data, today: Demo.today)
        Task { await readiness.refreshAndSync() }
    }

    // MARK: Which device to use

    private var recoverySection: some View {
        let options = setup.data.recoveryOrder
        return Section {
            Picker(selection: Binding(
                get: { readiness.state.preferredSource },
                set: { readiness.setPreferred($0, today: Demo.today) })) {
                Text("Automatic").tag(ReadinessSource?.none)
                ForEach(options, id: \.self) { Text($0.displayName).tag(ReadinessSource?.some($0)) }
            } label: {
                Text("Device for sleep and heart data").font(BLFont.body).foregroundStyle(BL.textPrimary)
            }
            .pickerStyle(.menu)
            .tint(BL.textSecondary)
            .settingsRow()
        } header: {
            ListHeading("Recovery source")
        } footer: {
            ListFooter("With more than one device, TriSpike uses the first with enough recent nights, in this order: Oura, WHOOP, Apple Watch, Garmin. Each device keeps its own usual range, because their numbers are not comparable. Changing the device restarts the 14 night learning period.")
        }
    }

    // MARK: Apple Health

    @ViewBuilder private var healthSection: some View {
        let asked = readiness.state.healthAsked
        let result = OnboardingDevicesStep.resultLine(asked: asked, status: readiness.status)
        Section {
            if asked {
                Button {
                    Task { await readiness.refreshAndSync() }
                } label: {
                    SettingRow(symbol: "arrow.clockwise", title: "Check for new data", mark: .none)
                }
                .settingsRow()
            } else {
                // The permission is still to ask for, so it is the one full-width action here.
                Button {
                    Task { await readiness.requestHealthAccess() }
                } label: {
                    Label("Allow Apple Health access", systemImage: "heart.text.square")
                }
                .buttonStyle(PrimaryButtonStyle())
                .bareRow()
            }
        } header: {
            ListHeading("Apple Health", lead: OnboardingDevicesStep.whyLine,
                        term: .hrv, termLabel: "What is heart rate variability?")
        } footer: {
            ListFooter([PrivacyCopy.health, result].compactMap { $0 }.joined(separator: " "))
        }
    }
}

/// One device: its glyph and name with a switch, and when it is on, its state and what it is used for.
private struct DeviceRow: View {
    var device: DeviceChoice
    @Binding var isOn: Bool
    var row: ReadinessPlainCopy.SourceRow?
    @ScaledMetric(relativeTo: .body) private var glyphSize: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var glyphWidth: CGFloat = 28
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        VStack(alignment: .leading, spacing: BL.Space.xs) {
            Toggle(isOn: $isOn) {
                HStack(spacing: BL.Space.m) {
                    Image(systemName: device.symbol)
                        .font(.system(size: glyphSize, weight: .semibold))
                        .foregroundStyle(BL.textPrimary)
                        .frame(width: glyphWidth)
                        .accessibilityHidden(true)
                    if type.isAccessibilitySize {
                        // Large text: the badge goes under the name, so the name never breaks inside a word.
                        VStack(alignment: .leading, spacing: BL.Space.xs) {
                            Text(device.title).font(BLFont.body).foregroundStyle(BL.textPrimary)
                            if device.isBeta { BetaBadge() }
                        }
                    } else {
                        Text(device.title).font(BLFont.body).foregroundStyle(BL.textPrimary)
                        if device.isBeta { BetaBadge() }
                    }
                }
            }
            .tint(BL.accent)
            if let row {
                VStack(alignment: .leading, spacing: BL.Space.xs) {
                    // "Just my phone" reads nothing, so it has no state to show.
                    if row.state != .notRead {
                        HStack(spacing: BL.Space.xs) {
                            Image(systemName: symbol(row.state)).accessibilityHidden(true)
                            Text(row.state.label)
                        }
                        .font(BLFont.label)
                        .foregroundStyle(ink(row.state))
                    }
                    Text(row.usedFor).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let note = row.note {
                        Text(note).font(BLFont.caption).foregroundStyle(BL.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.leading, glyphWidth + BL.Space.m)
                .accessibilityElement(children: .combine)
                .transition(.opacity)
            }
        }
    }

    private func symbol(_ state: ReadinessPlainCopy.SourceState) -> String {
        switch state {
        case .inUse: "checkmark.circle.fill"
        case .calibrating: "hourglass"
        case .paused: "pause.circle"
        case .notEnoughData: "questionmark.circle"
        case .standby: "checkmark.circle"
        case .notRead: "iphone"
        }
    }

    private func ink(_ state: ReadinessPlainCopy.SourceState) -> Color {
        switch state {
        case .inUse, .standby: BL.success
        default: BL.textSecondary
        }
    }
}
