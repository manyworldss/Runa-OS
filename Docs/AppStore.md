# Getting Runa onto the App Store

iPhone first; the Mac app comes later. Checked Dec 22, 2026. Requirements marked † are from Apple's own help pages (links at the end); check them again before submitting.

## Done

- **Privacy manifest** for the app and the widget: no tracking, nothing collected, and why Runa reads saved settings (`App/PrivacyInfo.xcprivacy`, `Widgets/PrivacyInfo.xcprivacy`).
- **Permission messages** say what Runa really does with the calendar, the microphone and speech.
- **Speech stays on the phone** on every iOS version Runa supports, so "Data Not Collected" is a true answer.
- **Encryption question** answered in the project (`ITSAppUsesNonExemptEncryption`).
- **Built with a current Xcode** (27.3; Apple asks for 26 or later †).
- **Test tools stay out.** Launch options for screenshots and speed checks only exist in debug builds.

## Needed before submitting

| What | Who | Notes |
|---|---|---|
| Privacy policy on a web page | Claude drafts, owner approves | Required for every app †. Also needs a link inside Runa's Settings, which isn't there yet. |
| Support page with a real way to reach you | Owner picks the contact | Required †. It's public, so not a personal address you'd rather keep private. |
| App privacy answers | Owner, in App Store Connect | "Data Not Collected", as long as nothing goes to a server. Turning on any cloud AI changes this answer. |
| Screenshots | Claude | One size for iPhone (6.5" or 6.9") †. After the icons and wording settle. |
| Name, subtitle, description, keywords, category, age rating | Owner, with drafts | "Runa" is one letter from Runna, a big running app. Worth deciding before launch, not after. |
| Free or paid | Owner | Buying anything in the app adds Apple's payment steps and more review. |
| iPhone only, or iPad too | Owner | The project says iPad and Vision Pro as well, and Runa has never been checked on either. iPad needs its own screenshots † and gets reviewed. Suggest iPhone only for 1.0. |
| Speed and feel on a real phone | Owner | Only measured in the simulator so far. |
| VoiceOver and large text, every screen | Claude | Labels are in place on most controls; not walked through end to end. |
| iCloud schema | Claude checks, owner deploys | Only when a synced type changes (`Docs/Developing.md`). |

## Rules to keep while building

- Ask for a permission when it's needed, and let Runa work without it.
- Anything that leaves the phone is off until you turn it on, and named.
- No health claims.
- No test data, placeholder text or dead buttons in a build that's sent in.

## Sources

- App privacy and the policy link: https://developer.apple.com/help/app-store-connect/reference/app-information/app-privacy/
- Support link and version details: https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/
- Screenshots: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
- Xcode version: https://developer.apple.com/support/upcoming-requirements/
