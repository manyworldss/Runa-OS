# Runa

A Mac and iPhone app that learns your rhythm: how long your tasks really take, how hard they really are, and when you handle hard work best.

This is **Runa v0.3**: a task timer on both devices with iCloud sync, plus one calendar card that tells you how heavy the rest of today (or, from the evening, tomorrow) looks. There's no AI yet; the card is plain rules you can read in `Sources/RunaCore/Forecast.swift`.

## What it does

1. **Before a task:** name it, pick a type, estimate the minutes, and predict how hard it will be (1–5).
2. **During:** the Mac menu bar shows whole minutes elapsed (not ticking seconds, which would pull your attention). The panel or phone screen shows the full timer; past your estimate it says how far over you are, without switching to a warning colour.
3. **After:** confirm the minutes (fix them if you forgot to stop), and rate how hard it actually was (1–5).

4. **The day card:** booked time ÷ waking hours gives light, steady or heavy (a deadline-like title such as "Essay due" raises it one step). On a steady or heavy day it offers your longest free stretch (45 min to 2 h) as a focus block. **Block it** adds the event to your calendar; **Not now** just records the answer. Every answer is saved, so after a month you can see which suggestions helped.

The first launch walks through setup: what Runa reads, which calendars count, your usual day, and an optional evening notification. Reopen it with **Setup** (Mac panel footer, or the bottom of the iPhone screen).

Start on one device and stop on the other. Your earlier difficulty guess is hidden while you rate, so it can't anchor your answer. Once 5 tasks are rated, Runa shows how your estimates compare with reality.

## Your data

- **Tasks live in a database synced by your iCloud account** (SwiftData with CloudKit). Nobody else can read it, including the developer.
- **The Mac exports** `tasks.csv` and `Days/YYYY-MM-DD.md` (one readable page per day) to a folder you choose. The default is `~/Library/Application Support/Runa`. Point it at your **Runa Research** vault's `Data` folder with **Change…** in the panel footer. Only the Mac writes files, so two devices never write the same file.
- **Tasks from Runa v0** are imported automatically on first launch from the default folder. If you'd moved them elsewhere, choose that folder with **Change…**; tasks are added by ID and never duplicated.

CSV columns: `id, date, start_hour, category, name, estimate_min, difficulty_before, start, end, actual_min, difficulty_after, difficulty_gap, time_ratio`. `difficulty_gap` is after minus before (negative = easier than expected). `time_ratio` is actual ÷ estimate.

## Layout

```
App/                 the Mac + iPhone app (SwiftUI, SwiftData); add to the Xcode project
Sources/RunaCore/    shared logic, no UI: TaskRecord, CSV, Calibration, DaySummary, Forecast
Tests/RunaCoreTests/ tests for RunaCore (swift test)
Runa/                the Xcode project, once you've created it (steps below)
```

## One-time Xcode setup

Requires Xcode 15 or later, macOS 14+, iOS 17+, and your paid Apple Developer account (needed for iCloud sync).

1. **Create the project.** Xcode → File → New → Project → **Multiplatform** → **App** → Next.
   - Product Name: `Runa`
   - Team: your developer team
   - Organization Identifier: something like `com.yourname`
   - Storage: **SwiftData**, and tick **Host in CloudKit**
   - Testing: None

   Save it in the **Runa-OS** folder (this repo). Untick "Create Git repository", since the repo already exists. Xcode creates `Runa-OS/Runa/`.
2. **Remove the template code.** In Xcode's left sidebar, delete `RunaApp.swift`, `ContentView.swift` and `Item.swift` (choose Move to Trash).
3. **Add Runa's code.** Drag the `App` folder from Finder into the `Runa` group in the sidebar. Choose **Reference files in place** (or "Create folders"), and make sure the **Runa** target is ticked. Don't copy the files.
4. **Add RunaCore.** Click the blue Runa project → **Package Dependencies** tab → **+** → **Add Local…** → choose the `Runa-OS` folder (it has `Package.swift`) → Add Package → add the **RunaCore** library to the **Runa** target.
5. **Signing & Capabilities** (Runa target):
   - **iCloud:** CloudKit should be ticked. Under Containers, click **+** and add `iCloud.` followed by your bundle ID (e.g. `iCloud.com.yourname.Runa`). Tick it.
   - **Background Modes:** make sure **Remote notifications** is ticked. That's how the other device hears about changes.
   - **App Sandbox:** remove it (trash icon). Runa isn't going on the App Store, and the sandbox would block exporting to your vault.
6. **App icon.** In the sidebar open **Assets** (Assets.xcassets), right-click **AppIcon** → Delete. Then drag `Design/AppIcon/AppIcon.appiconset` from Finder into the Assets list. It has the iPhone icon (default/dark and tinted, iOS 18+) and every Mac size.
7. **Run on the Mac:** destination **My Mac**, press ⌘R. The circled R appears in the menu bar.
8. **Run on the iPhone:** connect it by cable once. On the phone, turn on Settings → Privacy & Security → **Developer Mode** (it restarts). Choose the iPhone as the destination and press ⌘R. Make sure both devices use the same iCloud account.

Sync can take up to a minute the first time while iCloud sets up Runa's database.

### Updating to v0.3 (calendar card)

If you already set up v0.2, pull the branch, then:

1. **New files.** Check the sidebar shows `Anticipation.swift`, `CalendarService.swift`, `Views/DayCardView.swift` and `Views/OnboardingView.swift`. If not, drag them in (Reference files in place, Runa target ticked).
2. **Calendar permission text.** Runa target → **Info** tab → hover any row → **+** → **Privacy - Calendars Full Access Usage Description**. Value: `Runa reads your calendar on this device to see what's coming, and adds a focus block only when you tap Block it.` Without this the app crashes when it asks for access.
3. **Mac only:** Signing & Capabilities → **Hardened Runtime** → under Resource Access tick **Calendars**. (If you don't see Hardened Runtime, skip this.)
4. Press ⌘U to run the tests, then ⌘R on each device. Setup appears on first launch.

### If something goes wrong

- **"iCloud sync is off on this device"** appears in the app: the iCloud container from step 5 is missing or not ticked. Runa still works on that device alone.
- **Errors about "actor isolation" or "main actor":** in the target's Build Settings, search for **Default Actor Isolation** and set it to `nonisolated`.
- **Calendar prompt never appears on the Mac:** check step 2 and 3 of the update, then System Settings → Privacy & Security → Calendars and turn Runa on.
- **The menu bar icon doesn't appear:** it may be hidden behind the MacBook notch. Quit a few other menu bar apps to make room.

## Tests

`swift test` from the repo root, or open `Package.swift` in Xcode and press ⌘U.
