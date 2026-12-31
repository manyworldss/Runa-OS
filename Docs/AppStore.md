# Getting Runa onto the App Store

iPhone first; the Mac app comes later. Checked Dec 22, 2026. Requirements marked † are from Apple's own help pages (links at the end); check them again before submitting.

## Done

- **Privacy manifest** for the app and the widget: no tracking, nothing collected, and why Runa reads saved settings (`App/PrivacyInfo.xcprivacy`, `Widgets/PrivacyInfo.xcprivacy`).
- **Permission messages** say what Runa really does with the calendar, Reminders, the microphone and speech. Reminders is asked for only when someone turns it on.
- **Speech stays on the phone** on every iOS version Runa supports, so "Data Not Collected" is a true answer.
- **Encryption question** answered in the project (`ITSAppUsesNonExemptEncryption`).
- **Built with a current Xcode** (27.3; Apple asks for 26 or later †).
- **iPhone only for the first release** (owner, Dec 22). Tried on an iPad: it runs, but as a stretched phone screen. iPad can be added later; taking it away after release is what's hard. People can still get the iPhone app on an iPad, so it has to work there.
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
| Speed and feel on a real phone | Owner | Only measured in the simulator so far. |
| VoiceOver and large text, every screen | Claude | Labels are in place on most controls; not walked through end to end. |
| iCloud schema | Claude checks, owner deploys | Only when a synced type changes (`Docs/Developing.md`). |

## Apple's private cloud model

The owner wants it (Dec 22), off until someone turns it on. What Apple says:

- Free for apps from developers in the App Store Small Business Program with under 2 million first-time downloads. Each person gets a daily limit, higher with iCloud+.
- "User data is never stored" and "the data is only used for requests". Outside researchers can check it.
- Needs a phone with Apple Intelligence, a connection, and iOS 27 (from the tools in Xcode 27.3: `PrivateCloudComputeLanguageModel`). It reads about eight times as much at once as the on-device model.

**Applied to the Small Business Program on Dec 22; check for an answer around Dec 29.**

**Owner, before any of it can run:** once accepted, ask for the Private Cloud Compute entitlement. It needs the developer account holder.

**Decided Dec 22:** use it as soon as Apple says yes.

**Runa's side:** without it everything works as now. With it: pasted lists and messy lines first, where the small model struggles. Private events and medicine are never sent. Settings and setup say what is sent, and the privacy label is checked again.

## Free and Pro

Decided Dec 22: free, with a paid Pro (`Design/Decisions.md`). Before the public release, not before the test:

- Choose what's in Pro and what it costs. Owner.
- An upgrade page that shows both plans side by side, says the price and how to cancel, and has a clear way to stay free, a restore button, and links to the terms and privacy policy. Claude.
- Never on Today, and never in the middle of doing something.
- No ads in either plan, ever (the owner, Dec 22). Say it for both plans, never as something you pay for.

## Your name or a studio's

As an individual, the App Store shows the owner's legal name as the seller. To show a studio's name, the account has to belong to a legal entity such as an LLC, with a free D-U-N-S number; Apple doesn't accept a trade name. An existing account can be switched. Not needed for TestFlight. Best done before the public release, and after Apple has answered the Small Business application, which was made on the current account.

## Before 100 testers

| What | Who |
|---|---|
| Use this version on your own phone for a few days | Owner |
| Apple's review of the first build for outside testers, with a feedback email and a line on what to test | Owner sends, Claude drafts |
| Take the Gemini trial out of the build: `OutsideTrial.isIncluded = false` in `App/OutsideTrial.swift` | Claude |
| Teach voice in setup (`Design/Decisions.md`, "Setup teaches voice") | Claude |
| Approve `Testing/TesterBrief.md` (redrafted Dec 22) | Owner |
| Approve `Testing/Survey.md` (redrafted Dec 22). 6 in 10 is agreed; check the other numbers in `Testing/Plan.md` | Owner |
| Check that sync works in a TestFlight build | Claude checks, owner deploys if needed |
| 10 to 15 people first, the rest a week later | Owner |

## Rules to keep while building

- No build goes out with something we know is broken (the owner, Dec 23). The list is "Before the next build" in `Testing/Plan.md`.
- Ask for a permission when it's needed, and let Runa work without it.
- Anything that leaves the phone is off until you turn it on, and named.
- No health claims.
- No test data, placeholder text or dead buttons in a build that's sent in.

## Sources

- Individual or organization: https://developer.apple.com/help/account/membership/program-enrollment/ and https://developer.apple.com/help/account/membership/updating-your-account-information/
- Outside testers: https://developer.apple.com/help/app-store-connect/test-a-beta-version/invite-external-testers/
- App privacy and the policy link: https://developer.apple.com/help/app-store-connect/reference/app-information/app-privacy/
- Support link and version details: https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/
- Screenshots: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
- Private Cloud Compute: https://developer.apple.com/private-cloud-compute/ and https://developer.apple.com/videos/play/wwdc2026/319/
- Asking for it: https://developer.apple.com/contact/request/private-cloud-compute/
- Xcode version: https://developer.apple.com/support/upcoming-requirements/
