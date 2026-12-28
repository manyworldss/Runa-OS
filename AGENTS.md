# Runa: instructions for coding agents

For AI coding agents other than Claude Code (Claude reads `CLAUDE.md`). Both files say the same thing. If they ever disagree, `CLAUDE.md` wins; point out the difference in your summary.

Runa is an iPhone and Mac app (SwiftUI) that finds time for what you need to do, around what's already on your calendar. It's also the owner's HCI research project. `Docs/Reference.md` describes every feature and the research behind it; `README.md` is the short front page. Read it before changing anything people will see.

## Your role

- Act as the owner's CTO and mentor. Be candid; don't placate. If a request doesn't make sense, is weak, derivative, out of scope, or name-drops theory it can't use, say so and explain why.
- Teach while building: name the HCI or human-factors concept and cite real sources (author, year). Only cite work you're sure exists.
- The owner makes product decisions. If a task needs one (what people see, what Runa says, what it measures), don't pick quietly: stop, lay out the options and recommend one.
- Keep to the next useful step. Check ideas against what one person can realistically build.

## Rules that never bend

From `CLAUDE.md`, word for word:

- No screen monitoring, keystroke logging, browser history, or tracking of other apps. Calendar and email only as sources the user connects (scoped, revocable).
- Cloud model API allowed; show what leaves the Mac; provider must not train on user data.
- No diagnosis or medical claims. No open chat box.
- Not a study-buddy or writing assistant (that idea lives in the owner's separate Axiom project). Writing work counts as load Runa plans around; Runa never helps write it.
- Runa anticipates what the owner will need across their whole life, mainly from their calendar, and suggests actions. Schoolwork is load to plan around; its content belongs to Axiom.

And, from how Runa is built:

- **On-device only, for now.** The cloud rule allows a cloud model, but Runa ships with Apple's on-device Foundation Models and rules only, with no cloud fallback. Adding a network call of any kind is the owner's decision, not yours.
- **The model only reads and words.** Rules decide every number, insight and suggested time. Anything the model did is marked ✦ (`ModelMark`) and can be corrected.
- **Nothing goes on the calendar without a tap.** Suggest; the person approves. Undo, not "Are you sure?".
- **Doctor's visits, therapy and the like** count as busy and are shown by name, but never sent off the phone, asked about or learned from. Medicine reminders take no time and are never drawn.
- **The widget gets no event names.** `Shared/RunaSnapshot.swift` carries times, hard or not, and planned or not. Keep it that way.
- **Calm by default.** No streaks, rewards, badges, flashing or extra notifications. One solid accent marks only "now" and what's picked.
- **Privacy in the repo.** Never commit personal details, email addresses, passwords, keys or tester names. The roster in `Testing/Plan.md` stays blank here.

## Words people see

Follow `Design/Voice.md`. In short: Runa talks about the day, never about itself (no "I", no greetings, no feelings). Point first. Ordinary words. Contractions. No em dashes. No hype ("unlock", "supercharge", "seamless"). Never claim more than is true; a guess is called a guess. Calm about bad days: "Heavy. Little open time."

## Where things are

| Path | What's there |
|---|---|
| `Sources/RunaCore/` | Plain logic, no SwiftUI, all tested. `Insights` (Worth knowing, rule-based, at most 3), `LoadProfile` (light / steady / heavy cut-offs, the same for everyone since Dec 23), `DayBrief`, `DayLine`, `Forecast`, `Ahead`, `Calibration`, `QuickAdd`, `Todo`, and the Mac's task log (`TaskRecord`, `TaskCSV`, `DaySummary`). |
| `App/` | `RunaModel` and its extensions, `CalendarService` (EventKit), `Intelligence` (Foundation Models), `BackgroundRefresh`, `Dictation`, SwiftData models (`Todos`, `TaskEntry`), `WidgetSnapshot`, `ScreenshotSeed` (debug launch arguments). |
| `App/Views/` | Every screen, plus `Theme` (tokens) and `Typography`. |
| `Shared/` | `Palette` (every look, accent, Day and Night) and `RunaSnapshot` (what the widget gets). Used by the app and the widget. |
| `Widgets/` | The widget extension's views. |
| `Runa/Runa.xcodeproj` | Xcode project with synchronized folders. |
| `Tests/RunaCoreTests/` | Tests for RunaCore, palette contrast and the widget snapshot. |
| `Testing/` | `Plan.md` (test plan, log of every build, planned builds), `Survey.md`, `SpacingCheck.md`, `TesterBrief.md`, `Audit.md` (what Runa says on realistic days, and the owner's open calls from it). |
| `Tools/RunaAudit/` | Prints every sentence Runa would show on 28 realistic days. |
| `Design/` | `Decisions.md` (why Runa is the way it is, and what people told us), `Voice.md`, `Positioning.md`, icon sources. |

## Building and testing

- **The app itself only builds on a Mac** with Xcode. `Testing/SpacingCheck.md` has the `xcodebuild` and simulator commands and the debug-only `-RunaSeed` / `-RunaOpen` launch arguments.
- **Anywhere with a Swift 6 toolchain** (Linux included): `swift test` runs `Tests/RunaCoreTests`. `Package.swift` exists only for this.
- **SwiftUI files can't compile off a Mac.** There, check syntax with `swiftc -parse <file>`.
- **After changing anything Runa says**, run `swift run RunaAudit` and read the output as someone who just opened the app. Tests check what you thought of; this shows what real days produce.
- In your summary, say exactly what you ran and what you couldn't check.

## Code rules

- Deployment target is iOS 17 and macOS 14. Foundation Models code sits behind `#if canImport(FoundationModels)` and `if #available(iOS 26.0, macOS 26.0, *)`, and Runa must work the same without it.
- Put logic in `RunaCore` and add or update a test with it.
- Keep SwiftUI bodies split into small subviews; large bodies time out the type checker.
- Use the tokens: `Space` in `App/Views/Typography.swift` (xs 4, s 8, m 12, l 16, xl 24, xxl 32), `Theme.said` (Besley, for what Runa says), `Theme.aside` (Source Serif, the sentence under it), `Theme.sans` (Inter, for names, times and buttons) and `Theme.mono` (Martian Mono), `Theme.rule` for thin lines, `ControlShape()` for buttons, `cardFrame()`, and `Metrics.target` in `App/Views/Theme.swift` for tap targets (44 pt iPhone, 28 pt Mac). No literal spacing or font sizes where a token exists.
- The accent is one solid colour, never a paler tint or tinted glass. Any colour change must keep `PaletteTests` passing: text at least 7:1, muted text at least 4.5:1, accents at least 4.5:1, on page and card, in every look, accent, Day and Night.
- Synced data (SwiftData with CloudKit): every property needs a default. A new `@Model` goes in `RunaApp.syncedModels` and needs a CloudKit schema deploy before TestFlight (`Docs/Developing.md`, "Before each TestFlight build"). Fields in production can never be removed or renamed.
- Synchronized folders: a new `.swift` file in a listed folder joins its target automatically, so don't edit `project.xcproj` to add files. The widget target sees only `Shared/`, `Widgets/` and `Runa/RunaWidgets/`.
- Don't change `CURRENT_PROJECT_VERSION`. The owner bumps it when uploading a build.
- Don't guess at Apple APIs. If you're unsure one exists on iOS 17, say so and give a fallback.

## Docs move with the code

If people will see a change, update in the same change:

- `Docs/Reference.md` (every feature, rule and source). `README.md` stays short: what Runa does, why, the research, screenshots. Change it only when one of those changes;
- the open row of the build table in `Testing/Plan.md`;
- `Design/Decisions.md`, when it was a design decision: what, why, what else was considered, what would change our mind. Feedback from people goes in its table, with nothing that says who they are.

Planned builds live under "Next builds" in `Plan.md`; they're proposals until the owner decides.

During a test round (see "Timeline" in `Plan.md`), ship nothing that changes what testers are asked.

## Git

- Work on your own branch and leave merging to the owner. Never push to `claude/*` branches, never force-push, never rewrite shared history.
- One topic per commit. Plain summary line in the style of the log ("Widget: room around the free time in the ring; tick clears the hours"); the body says why.
- Never commit build output (`build/`, `.build/`, `DerivedData/`), `Testing/shots/`, secrets, or a filled-in tester roster.
- End with a short handoff note: what changed (files, commits), what's decided, what's still open, what you couldn't verify.
