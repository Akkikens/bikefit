# TriSpike 1.0: App Store privacy, age rating and compliance answers

Source of truth for the App Store Connect forms. Answers follow docs/specs/tri-spec.md section 9 and tri-annex.md section I. Where Apple's form wording could not be checked from here, it says so: confirm on the live form before submitting.

## App Privacy ("nutrition label")

**Answer: Data Not Collected.** Tracking: No.

Why it holds, and what would break it:

- All processing is on device. The 1.0 build makes no network requests, has no accounts, no analytics, no ads, no third party SDKs, no remote notifications. Apple's definition treats on device processing as not collected.
- Health data is read through HealthKit with permission and stays on the phone. It is never used for advertising. It is never sent anywhere.
- Crash information reaches the developer only through Apple's opt in reporting, which is not collection by the app.
- **Condition for the label:** the shipped build must have an empty `TSStravaProxyBaseURL` in Info.plist. The optional Strava upload code is compiled in but stays off (nothing is shown and nothing is sent) while that value is empty. If a build ever ships with a proxy address, the label question reopens (spec section 9: per upload consent screen, check Apple's optional disclosure criteria, or update the label first). Verify this in the release archive, see audit.md.
- Support email handling (used only to answer, then deleted) is described in the policy.

## Privacy manifest

`spikes/TriSpike/App/PrivacyInfo.xcprivacy`: tracking false, no tracking domains, no collected data types, one required reason API: UserDefaults with reason CA92.1 (app's own preferences). Source scan found UserDefaults only for the app's own settings, and no file timestamp, disk space or boot time APIs in the app target. The widget extension does not use UserDefaults. Re-scan before upload.

## HealthKit

- Entitlement `com.apple.developer.healthkit` is on. No clinical records and no background delivery entitlement are requested.
- Read: workouts, heart rate, heart rate variability, resting heart rate, sleep, cycling power. Share (write): workouts recorded by the phone player only.
- Purpose strings (Info.plist), both plain and specific:
  - Read: "TriSpike reads your sleep, resting heart rate and heart rate variability to compare each night with your own usual range. It all stays on your phone."
  - Write: "TriSpike saves workouts you record with its phone player so they appear in Health."
- Guideline 5.1.3 and 2.5.1: the listing states what Health data is used for and that it is not used for advertising (see the metadata description). No HealthKit data goes to iCloud (no iCloud use in 1.0).
- Health permission is asked only after explaining why, which onboarding does.

## Age rating

Apple's age rating questionnaire was updated in 2025 (ratings 4+, 9+, 13+, 16+, 18+). Recommended answers, to be re-checked on the live form:

| Topic | Answer |
|---|---|
| Violence, sexual content, nudity, profanity, horror, mature or suggestive themes | None |
| Alcohol, tobacco or drug references | None |
| Gambling, contests, simulated gambling | None |
| Unrestricted web access | No |
| User generated content, messaging, user to user contact | No |
| Medical or wellness topics | Fitness and training plans only, no diagnosis or treatment content (pick the form's closest option) |
| In app purchases or loot boxes | None (no StoreKit code ships active) |

The final rating is computed by Apple from these answers. I could not run Apple's calculator here, so the resulting rating is unverified. Expect 4+ or close to it. Do not choose "Made for Kids".

## Export compliance

- `ITSAppUsesNonExemptEncryption = NO` is set in Info.plist (added to project.yml). The app uses only encryption built into iOS (system TLS for the optional, off by default Strava call, and the Keychain), which is exempt. With the key set, App Store Connect does not ask on each upload.
- If ever asked: only exempt encryption built into the OS. This is the common reading of the rule; confirm against the form text.

## Other declarations

- Content rights: no third party content. Marks used only to describe compatibility: Apple Watch, Apple Health, WorkoutKit. No other brands, no competitor names.
- Advertising identifier (IDFA): No.
- Accessibility declarations: declare only what the build has been verified to support on device (for example Dynamic Type, VoiceOver, Reduce Motion, sufficient contrast). A contrast test exists in `Tests/ThemeContrastTests.swift` (uncommitted at the time of writing). The exact form fields were not checkable from here.
- Pricing: Free, all territories. No Paid Apps Agreement, no products, no StoreKit configuration (hard rule: free, no revenue).
- Sign in required: No. Demo account: not needed.
- EU Digital Services Act trader status: set in App Store Connect by the account holder if the app is offered in the EU. Not decided here.
- Privacy policy and support URLs are required. Drafts for both are in `site/` and need a host, see README.
- Notifications: local only, runtime permission, no Info.plist string.
- Background modes: audio, used only for spoken step cues in the phone player (reviewer note included). Live Activities: supported (player countdown on the Lock Screen).
- Data deletion: annex I promises a "Delete everything" button. **It does not exist in the current source** (no match in the app target), so either build it or remove the promise from the policy before submitting. See audit.md.
