# TriSpike 1.0 pre-submission audit

Audited against the source tree at the time of writing (spikes/TriSpike, committed HEAD plus another session's uncommitted theme work, which builds). Method: source greps, a simulator build, the generated bundle's Info.plist, and the spec's rules (tri-spec.md sections 6, 9, 14, 15; tri-annex.md).

## Fixed in this pack

| Item | State |
|---|---|
| No app icon at all (no asset catalog) | Added `App/Assets.xcassets/AppIcon.appiconset` with light, dark and tinted 1024 icons, `ASSETCATALOG_COMPILER_APPICON_NAME` set. Simulator build succeeds and the bundle contains `Assets.car` and the icon name. |
| Version mismatch (project.yml 0.1, Info.plist 1.0) | `MARKETING_VERSION` set to 1.0. Bundle reports 1.0. |
| Export compliance prompt on every upload | `ITSAppUsesNonExemptEncryption = false` added. |
| No listing text, no review notes, no policy pages | Drafts in `metadata/` and `site/`, with `check.py` enforcing limits, banned words, dashes and emails. |
| Privacy and support section, Delete everything | `App/Screens/PrivacyAndDataView.swift` plus one line in `MethodsView.swift`; tests pass (see below). |
| Screenshots | Draft frames at 1320 x 2868 in `screenshots/draft/` plus a repeatable `capture.sh`. |

## Blockers before upload (not done here)

1. **(Built, needs a final pass) In app privacy policy and support entry points.** Added a "Privacy and your data" section to Methods with an offline privacy policy screen and, when `TSPrivacyPolicyURL` and `TSSupportURL` in Info.plist hold https addresses, web links (both empty now, so the support row is hidden until the site is live; fill them in project.yml at release). The original gap: The spec lists "Methods, privacy and support screens" for 1.0. No link or screen exists in the app (nothing matches privacy or support in the Methods screen). Apple requires the privacy policy URL in App Store Connect and expects it reachable in the app for apps that handle health data (guideline 5.1.1(i), 5.1.3). Needs a small Methods section linking to the hosted pages. Not built here because it touches app UI that another session is editing.
2. **(Built) "Delete everything".** Erases setup, plan, completions, readiness data, settings, optional Strava Keychain item and pending notifications, then returns to setup (verified in the simulator). Covered by `DataEraserTests`. Health app data is not touched, and the dialog says so.
3. **No site host yet.** `site/` is static HTML ready for the Vercel site, but privacy and support URLs are placeholders (`TODO_SITE_URL`) and the support contact is `[SUPPORT_EMAIL]`. The real address must not be committed to this public repo, so insert it at deploy time.
4. **Name risk (spec section 14).** No USPTO search and no full App Store browse for "TriSpike" has been run. Fallbacks with zero exact results on 2026-11-06: Taperline, Tricadence. Do this before creating the App Store Connect record, because the name is reserved on creation.
5. **Theme is undecided.** `docs/design/themes/` compares three looks (Voltage, Tideline, Midnight plum). The draft screenshots use whatever the working tree defaults to. Recapture with `capture.sh <app> <outdir> <theme>` after the choice. The icon is theme independent on purpose (it uses the sport colours from the tokens).
6. **Spec gates not evidenced in the repo:** the live test concluding (spec sections 11 and 15), coach or experienced triathlete review of the three template families named in Methods, 70.3 template status (the description names Half Iron, drop it from the listing if it is cut), and the string scanning unit test across all strings, metadata and site copy against the banned list (only the three Safety.strings exemptions allowed). `check.py` here covers the listing and site only. A full scan test across all app strings was not found among the tests.
7. **Shipping config check.** Confirm in the release archive that `TSStravaProxyBaseURL` is empty (Data Not Collected depends on it). The Lab screen is `#if DEBUG` only, which is good.
8. **Uncommitted work by another session** (themes, appearance card, contrast tests) must land and be tested before the archive is cut.
9. **Device checks only a person can do:** a real Apple Watch scheduling pass for WorkoutKit (spike results are in spikes/TriSpike/RESULTS.md), Live Activity on a real phone, background audio cues with the screen locked, VoiceOver and Dynamic Type passes, a fresh install through onboarding with Health permission declined, and TestFlight review.

## Caveat on the in-app change

`MethodsView.swift` has another session's uncommitted edits, so my one added line (`PrivacyAndDataSection()` after `glossaryLink`) is in the working tree but was not committed with them. Commit it together with their theme work. The test target currently fails to compile in the working tree because the other session's `ThemeContrastTests.swift` references palette members that do not exist yet; `DataEraserTests` was verified in an isolated copy without that file (3 of 3 pass).

## Observations that are fine

- Banned words scan of app strings: "doctor" and "injury" appear only in the onboarding acknowledgement (one of the three exempt strings). "diagnostics" appears only in the debug-only Lab screen.
- No en or em dashes in the app target sources.
- No third party SDKs, no StoreKit use in the app target, no AdSupport, no analytics.
- Spike harnesses (Probes, SpikeLog) are compiled in but run only with explicit launch arguments (`-spikeSelfTest`, `-spikeDeviceRun`, `-spikePlayerSmoke`). Consider moving them behind `#if DEBUG`; low risk, small cleanup.
- Design capture launch arguments (`-skipOnboarding`, `-screen`, `-theme`, `-resetSetup`) are readable in release builds too. Harmless, but review whether `-skipOnboarding` should be DEBUG only.
- Portrait only, iPhone only, iOS 18 minimum, background mode audio justified in the reviewer notes.

## Submission order

1. Fix blockers 1, 2, 4, 5 and 8. 2. Deploy `site/` and fill the three URLs. 3. Recapture screenshots. 4. `python check.py` must pass. 5. Create the App Store Connect record (name, bundle id, primary language), fill the forms from `privacy-and-compliance.md`, upload listing text and screenshots. 6. Archive a Release build, upload, run TestFlight, then submit with the reviewer notes. Release after approval is the spec's plan.
