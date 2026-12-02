import SwiftUI
import UserNotifications

/// Wipes everything TriSpike keeps on this phone. Workouts and other data in the Health app belong to Health and are not touched.
enum DataEraser {
    @MainActor
    static func eraseAll(defaults: UserDefaults = .standard) {
        UserSetup.shared.reset()
        ReadinessCoordinator.shared.reset()
        EngineAdapter.shared.clearCompletions()
        // Strava: the phone forgets the connection at once (Keychain, shared list, the Connected label), then Strava
        // is asked to revoke access in the background. The Keychain is cleared directly too, in case the client was
        // built without a proxy address.
        StravaClient.shared.disconnectForErase()
        StravaTokenStore.keychain().clear()
        StravaUploadLog(defaults: defaults).clear()
        // Workouts this app put on the Apple Watch schedule come off it. Finished workouts in Health are not touched.
        Task { await WatchSender.shared.removeEverythingFromWatch() }
        // The look goes back to the first theme now, not at the next launch.
        ThemeStore.shared.theme = Theme.allCases[0]
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        // Catch all, last, clears every remaining key (eased weeks, plan start, theme), so nothing the steps above rewrote survives.
        if defaults === UserDefaults.standard, let id = Bundle.main.bundleIdentifier {
            defaults.removePersistentDomain(forName: id)
        } else {
            for key in defaults.dictionaryRepresentation().keys { defaults.removeObject(forKey: key) }
        }
    }
}

/// Web addresses for the hosted privacy policy and support page. Read from Info.plist; empty means the row is hidden
/// (the policy is always readable inside the app).
enum PrivacyLinks {
    static func url(_ key: String, bundle: Bundle = .main) -> URL? {
        guard let raw = (bundle.object(forInfoDictionaryKey: key) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, let url = URL(string: raw), url.scheme?.lowercased() == "https", url.host != nil else { return nil }
        return url
    }
}

/// The policy in plain words, readable offline. Mirrors the hosted page.
struct PrivacyPolicyView: View {
    var webURL: URL?

    static let sections: [(String, String)] = [
        ("The short version", "TriSpike keeps everything on your phone. It has no accounts, no ads, no analytics and no tracking, and it sends nothing anywhere."),
        ("What it uses", "Your plan, race, settings and fitness numbers, stored on your phone. With your permission, sleep, resting heart rate and heart rate variability from Apple Health, used only to compare each night with your own usual range. Workouts you record with the phone player are saved to Health with your permission. TriSpike also looks at the workouts it saved itself, to mark a session done on your plan. If you send a session to your Apple Watch, it goes to the Workout app through Apple's own sync."),
        ("What it does not do", "It does not send your data anywhere, use advertising or analytics tools, build a profile, or use Health data for advertising."),
        ("Keeping and deleting", "Your data lives in the app on your phone and in your own device backup. Delete everything, under Privacy and your data in the Learn tab, erases it, and so does removing the app. Data in the Health app belongs to Health and is managed there."),
        ("Permissions", "You can change Health and notification permissions at any time in iOS Settings. The app keeps working without them. Notifications are created on your phone."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BL.Space.sectionGap) {
                ForEach(Self.sections, id: \.0) { title, text in
                    VStack(alignment: .leading, spacing: BL.Space.headingGap) {
                        SectionHeading(title)
                        Text(text).font(BLFont.body).foregroundStyle(BL.textPrimary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let webURL {
                    Link(destination: webURL) {
                        HStack(spacing: BL.Space.xs) {
                            Text("Read it on the web").font(BLFont.bodyEmphasis).underline()
                            Image(systemName: "arrow.up.right").font(BLFont.caption.weight(.semibold))
                                .accessibilityHidden(true)
                        }
                        .foregroundStyle(BL.textPrimary)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                }
            }
            .padding(.horizontal, BL.Space.gutter)
            .padding(.top, BL.Space.l)
            .padding(.bottom, BL.Space.xl)
            .frame(maxWidth: BL.Space.readingWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(BL.background.ignoresSafeArea())
        .navigationTitle("Privacy policy")
        .navigationBarTitleDisplayMode(.inline)
    }
}
