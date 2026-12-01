# TriSpike 1.0 pre-submission audit

First audited against the tree of early November 2026. Updated 2026-12-01 after a second audit pass (three reviews: defects, product, store readiness) and the fixes that followed. Method on 2026-12-01: `xcodebuild test` on the iPhone Duo simulator (iOS 27.1), 209 tests, 0 failures, 1 skipped; a Release build for the generic iOS Simulator with signing off; the built bundle's Info.plist and symbols; `python3 check.py`. Not done: any run on a real iPhone or Apple Watch, a signed archive, and App Store Connect.

## Fixed in this pack

| Item | State |
|---|---|
| No app icon at all (no asset catalog) | Added `App/Assets.xcassets/AppIcon.appiconset` with light, dark and tinted 1024 icons, `ASSETCATALOG_COMPILER_APPICON_NAME` set. Simulator build succeeds and the bundle contains `Assets.car` and the icon name. |
| Version mismatch (project.yml 0.1, Info.plist 1.0) | `MARKETING_VERSION` set to 1.0. Bundle reports 1.0. |
| Export compliance prompt on every upload | `ITSAppUsesNonExemptEncryption = false` added. |
| No listing text, no review notes, no policy pages | Drafts in `metadata/` and `site/`, with `check.py` enforcing limits, banned words, dashes and emails. |
| Privacy and support section, Delete everything | `App/Screens/PrivacyAndDataView.swift` plus one line in `MethodsView.swift`; tests pass (see below). |
| Screenshots | Draft frames at 1320 x 2868 in `screenshots/draft/` plus a repeatable `capture.sh`. |

## Fixed on 2026-12-01

| Item | State |
|---|---|
| Send to watch showed "On your watch" without sending anything | The button now schedules the session through WorkoutKit (`App/Model/WatchSender.swift`) and shows the confirmation only after the schedule holds the workout. No paired watch, no permission and a watch that does not take the workout each get a plain message and Start on phone. Race morning sends the swim, bike, run workout the same way. Covered by `WatchAndSessionStateTests` with a stand in scheduler. Not yet run against a real watch, see blocker 1. |
| Dead buttons on the session screen | Mark done and Skip work and can be undone. Move and Pool version are removed until they exist. `check.py` now fails on any button with an empty action. |
| Listing described features the app does not have | Share code, post race debrief, daily check-in, reminder notifications, "every swim has a pool option" and the Methods screen wording are gone from the description, review notes and the 4.3 reply. `check.py` holds a list of those phrases and fails if one returns. |
| Health types in the notes and policies did not match the code | Every text now says the same three read types as the code and the purpose string: sleep, resting heart rate, heart rate variability. Changed in the review notes, description, `site/privacy.html`, `site/support.html`, the in-app policy and `privacy-and-compliance.md`. |
| Test target did not compile | `ThemePalette` has the brick and strength members the contrast test reads, with values that pass it. The whole suite runs again. |
| Phone player stalled after a skip, could hand the Live Activity an inverted range, counted pauses in the Health workout, and could leave stale notifications | Timing moved into `PlayerTimeline` with 15 tests. Pauses are written to Health as pause and resume events. The widget clamps the range as well. |
| Time Sensitive notification level without the entitlement | Removed. Step notifications use the default level. |
| Spike harness and launch arguments in the store binary | `Probes`, `WatchProbe` and the Lab screen compile in Debug only, `SpikeLog` keeps and writes nothing in Release, and every launch argument reads as not set in Release. Checked in the Release build: no probe symbols and no WatchConnectivity link. |
| Version numbers written twice | Both Info.plist files read `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION`. The built app and widget both report 1.0 (1). |
| Review notes walkthrough | Rewritten: 9 setup screens, the Learn tab, "Just my phone", where the Health sheet really appears, where Privacy policy and Delete everything live. |
| Third party brands | `privacy-and-compliance.md` now lists WHOOP, Oura and Garmin as named in the app and why. Screenshot 6 is recaptioned and flagged as optional. |

## Blockers before upload (not done here)

1. **Apple Watch pass on a real device.** Send to watch is built on the documented WorkoutKit calls, but no Apple Watch has ever been paired to a test phone (see `spikes/TriSpike/RESULTS.md`, device runs 1 and 2). Before the listing leads with the watch: pair a watch, send a run, a pool swim, a brick and the race, and check each one in the Workout app. If this cannot be done before 1.0, hide the button and rewrite the subtitle, promotional text and the watch section of the description around the phone player.
2. **Background audio with the screen locked.** The app declares the audio background mode for spoken step cues, which are short with silence between them. Run the locked 30 minute test in RESULTS.md on a phone. If the voice does not survive locking, drop the audio mode and rely on the step notifications and the Live Activity. The description already promises only the notification and the countdown when locked.
3. **Health workout duration with pauses.** Pauses are written as pause and resume events; that the saved workout's duration then leaves them out was not checked against a real Health store (the simulator cannot answer the permission sheet unattended).
4. **No site host yet.** `site/` is static HTML ready for the Vercel site, but privacy and support URLs are placeholders (`TODO_SITE_URL`), the support contact is `[SUPPORT_EMAIL]` and the policy date is `TODO_DATE`. The real address must not be committed to this public repo, so insert it at deploy time. `TSPrivacyPolicyURL` and `TSSupportURL` in project.yml are empty, so the in-app Support row is hidden until they are set. `python3 check.py --release` fails until all of these are filled.
5. **Name risk (spec section 14).** No USPTO search and no full App Store browse for "TriSpike" has been run. Fallbacks with zero exact results on 2026-11-06: Taperline, Tricadence. Do this before creating the App Store Connect record, because the name is reserved on creation.
6. **Theme is undecided, and the draft screenshots are stale.** `docs/design/themes/` compares three looks. The drafts predate Mark done, Skip, Change your answers and the new Send to watch states. Recapture needs a 6.9 inch simulator, which this Mac did not have on 2026-12-01 (only iPhone Duo on iOS 27.1).
7. **Spec gates not evidenced in the repo:** the live test concluding (spec sections 11 and 15), coach or experienced triathlete review of the three template families, 70.3 template status (the description names Half Iron, drop it from the listing if it is cut), and a string scanning unit test across all app strings against the banned list.
8. **Shipping config check.** Confirm in the release archive that `TSStravaProxyBaseURL` is empty (Data Not Collected and "no network requests" in the review notes both depend on it).
9. **Device checks only a person can do:** Live Activity on a real phone, VoiceOver and Dynamic Type passes over the new states (done, skipped, sending to watch, the edit setup flow), a fresh install through onboarding with Health permission declined, and TestFlight review.

## Observations that are fine

- Banned words scan of app strings: "doctor" and "injury" appear only in the onboarding acknowledgement (one of the three exempt strings). "diagnostics" appears only in the debug-only Lab screen.
- No en or em dashes in the app target sources.
- No third party SDKs, no StoreKit use in the app target, no AdSupport, no analytics.
- Spike harnesses and every launch argument are Debug only since 2026-12-01. Screenshots are captured from a Debug build, as `screenshots.md` says, so the capture arguments still work there.
- Portrait only, iPhone only, iOS 18 minimum, background mode audio justified in the reviewer notes.

## Submission order

1. Clear blockers 1 to 6. 2. Deploy `site/` and fill the three URLs, the contact and the date; `python3 check.py --release` must pass. 3. Recapture screenshots. 4. `python check.py` must pass. 5. Create the App Store Connect record (name, bundle id, primary language), fill the forms from `privacy-and-compliance.md`, upload listing text and screenshots. 6. Archive a Release build, upload, run TestFlight, then submit with the reviewer notes. Release after approval is the spec's plan.
