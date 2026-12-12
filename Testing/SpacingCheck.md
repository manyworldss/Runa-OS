# Spacing check

**For Claude Code running on the owner's Mac.** Runa's code is often written in a cloud session that can't compile it or see the screen. This is how to open the app on the Mac, look at every screen, and fix spacing and alignment problems. Run it after pulling a build that changed views.

## 1. Build and open it in the simulator

From the repo root:

```sh
# Pick a small and a large phone. List what's installed with: xcrun simctl list devices available
SMALL="iPhone SE (3rd generation)"
LARGE="iPhone 16 Pro Max"

xcrun simctl boot "$SMALL" 2>/dev/null; open -a Simulator
xcodebuild -project Runa/Runa.xcodeproj -scheme Runa \
  -destination "platform=iOS Simulator,name=$SMALL" \
  -derivedDataPath build/sim build
# If signing fails (iCloud needs a team), add CODE_SIGNING_ALLOWED=NO. Runa then runs
# without iCloud sync and says so at the bottom of the home screen; layout is the same.

xcrun simctl install booted build/sim/Build/Products/Debug-iphonesimulator/Runa.app
xcrun simctl privacy booted grant calendar com.runaOS.Runa
xcrun simctl launch booted com.runaOS.Runa -RunaSeed YES
```

`-RunaSeed YES` skips setup, puts a sample week in the simulator's calendar (a packed Thursday, an empty last day, one very long event title, a private "Dentist") and adds five to-dos, one with a long name. It only exists in debug builds in the simulator, and runs once per install. To start over: `xcrun simctl uninstall booted com.runaOS.Runa`.

To open a screen without tapping, relaunch with `-RunaOpen <screen>` as well: `bottom` (Home scrolled to the end), `week`, `settings`, `peek` (tomorrow's Day peek), `pick:Econ essay` (Week while planning that to-do), `editor:Econ essay`, `compose:dentist thu 3pm` (the add bar, typed), `voice` (listening, with a fake voice). For setup, launch with `-onboarded NO`. Like the seed, these exist only in debug builds in the simulator (`DebugTour` in `App/ScreenshotSeed.swift`).

Screenshots: `xcrun simctl io booted screenshot Testing/shots/<screen>.png` (the `shots` folder is for you; don't commit it).

If you can't tap in the simulator from the terminal, ask the owner to move between screens and tell you when each is up, or use computer use if it's available.

## 2. Every screen, in four conditions

Run the pass on the small phone and the large phone, in light and dark, and at the default and the largest text size Runa allows:

```sh
xcrun simctl ui booted appearance dark            # or light
xcrun simctl ui booted content_size accessibility-extra-large   # Runa caps text at this size
xcrun simctl ui booted content_size large         # the default
```

| Screen | How to get there | Look closely at |
|---|---|---|
| Home | launch | The day line's "what's next" label (above the line, by the dot): does it hit a tall loop or the date header? Accent loops for planned to-dos. The header row: date, gear, **Week**. |
| To-dos on Home | scroll | The **TIGHT · FRI** tag next to a long to-do name: the name should wrap or truncate, never the tag. Group titles' spacing. |
| Day card | Home | The planned line, the plan row, the buttons' alignment. |
| Add bar | tap the field, type `dentist thu 3pm` | **Add to calendar** row: label and "Thu, 3:00 PM" on one line? "OR AS A TO-DO · HOW HARD?" wrapping. The three difficulty buttons' height. |
| Add bar | type `econ essay due fri` | The preview without a time: chips (date, size) don't crowd the name. |
| Voice | launch with `-RunaOpen voice` (a fake voice; the real mic doesn't work in the simulator) | The voice fan's height (96 pt) and the fan staying inside it with 4+ to-dos heard; numbered lines: number and text on one baseline. |
| Week | **Week** at top right | Each row: weekday and date column, line, hours column. At the largest text the date column (36 pt) may clip. "Due: …" and the time chips should start exactly under the line, not under the date. Section header trailing text vs the title. |
| Week, planning | tap a to-do chip | The suggestion row ("Runa suggests …" + **Plan it**). Chips under every day. "No free half hour." lines. |
| Week, bottom | scroll down | Looking back toggle (44 pt tall), Coming up card, Worth knowing list, the on-device model record. |
| Day peek | tap a day row on Week | Line, times under it, free-time rows with **Plan…**. |
| Settings | gear | Every group; the accent grid (5 across) on the small phone. |
| To-do editor | tap a to-do | Push-to chips, difficulty and size rows. |
| Widgets | long-press the Home Screen, **+**, Runa; add small, medium and large (or use the `#Preview`s in `Widgets/RunaWidgets.swift`) | Small: the free time fits inside the ring, the free line on one line. Medium: the level and its readings on one row (the level shrinks before anything cuts off). Large: seven week rows, none clipped. The fonts are Inter and Martian Mono, not the system font (if not, the fonts in `Runa/RunaWidgets/Fonts` aren't in the widget's bundle). |

## 3. What counts as a spacing problem

- Text touching or overlapping other text, an icon, or the screen edge.
- Things that should share a left edge but don't. On Home everything sits on one edge (see the comment at the top of `App/Views/PhoneView.swift`).
- Text that's cut off when it should wrap, or wraps into a ragged second line where one line was meant.
- Padding that isn't one of the spacing steps in `App/Views/Typography.swift` (`Space`: 4, 8, 12, 16, 24, 32), or that differs between two things that look the same.
- Tap targets under 44 pt.
- Anything that only breaks at the largest text size, or only in dark mode.

## 4. Fix, then report

Fix what you find in the SwiftUI views, using the `Space` steps rather than new numbers. Build, relaunch with the same seed, and take the screenshot again to confirm.

Then commit (`Spacing fixes from a simulator pass`) on the branch you're on, and tell the owner, for each fix: the screen, what was wrong, and the file and line. List anything you saw but didn't fix, and why.
