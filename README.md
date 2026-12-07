# Runa

A Mac and iPhone app that learns your rhythm: how long your tasks really take, how hard they really are, and when you handle hard work best.

This is **Runa v0.2**, a task timer for collecting that data, now on both devices with iCloud sync. There's no AI yet.

## What it does

1. **Before a task:** name it, pick a type, estimate the minutes, and predict how hard it will be (1–5).
2. **During:** the Mac menu bar shows whole minutes elapsed (not ticking seconds, which would pull your attention). The panel or phone screen shows the full timer; past your estimate it says how far over you are, without switching to a warning colour.
3. **After:** confirm the minutes (fix them if you forgot to stop), and rate how hard it actually was (1–5).

Start on one device and stop on the other. Your earlier difficulty guess is hidden while you rate, so it can't anchor your answer. Once 5 tasks are rated, Runa shows how your estimates compare with reality.

## Your data

- **Tasks live in a database synced by your iCloud account** (SwiftData with CloudKit). Nobody else can read it, including the developer.
- **The Mac exports** `tasks.csv` and `Days/YYYY-MM-DD.md` (one readable page per day) to a folder you choose. The default is `~/Library/Application Support/Runa`. Point it at your **Runa Research** vault's `Data` folder with **Change…** in the panel footer. Only the Mac writes files, so two devices never write the same file.
- **Tasks from Runa v0** are imported automatically on first launch from the default folder. If you'd moved them elsewhere, choose that folder with **Change…**; tasks are added by ID and never duplicated.

CSV columns: `id, date, start_hour, category, name, estimate_min, difficulty_before, start, end, actual_min, difficulty_after, difficulty_gap, time_ratio`. `difficulty_gap` is after minus before (negative = easier than expected). `time_ratio` is actual ÷ estimate.

## Layout

```
App/                 the Mac + iPhone app (SwiftUI, SwiftData), compiled by the Xcode project
Sources/RunaCore/    shared logic, no UI: TaskRecord, CSV, Calibration, DaySummary
Tests/RunaCoreTests/ tests for RunaCore (swift test)
Runa/                the Xcode project (Mac + iPhone target)
```

## One-time Xcode setup

The Xcode project is already in `Runa/` (Xcode 27 format). It compiles `App/` and `Sources/RunaCore/` in place (no package link; `Package.swift` is only for `swift test`), so edits there are what the app runs. App Sandbox is off (it would block exporting to your vault), and background push is on for iPhone sync. The bundle ID is `com.runaOS.Runa`. Deployment targets are macOS 14 and iOS 17, matching `Package.swift`.

What's left needs your Apple account, so it happens in Xcode:

1. **Open** `Runa/Runa.xcodeproj`.
2. **Signing & Capabilities** (Runa target) → **+ Capability**:
   - **iCloud:** tick **CloudKit**. Under Containers click **+** and add `iCloud.com.runaOS.Runa`, then tick it. Container IDs are permanent, so check the spelling. Make sure the saved ID starts with `iCloud.`.
   - **Push Notifications** (and on the Mac, **Background Modes → Remote notifications** if Xcode offers it). This is how the other device hears about changes.
3. **Run on the Mac:** destination **My Mac**, ⌘R. Runa opens a window and shows the circled R in the menu bar.
4. **Run on the iPhone:** connect it by cable once and turn on Settings → Privacy & Security → **Developer Mode** (it restarts). Choose the iPhone as the destination, ⌘R. Both devices must use the same iCloud account.

The app icon (`Design/AppIcon/AppIcon.appiconset`) is already installed in `Runa/Runa/Assets.xcassets`.

Sync can take up to a minute the first time while iCloud sets up Runa's database.

### If something goes wrong

- **"iCloud sync is off on this device"** appears in the app: the iCloud container from step 2 is missing or not ticked. Runa still works on that device alone.
- **Errors about "actor isolation" or "main actor":** the project sets **Default Actor Isolation** to `nonisolated`. Xcode 27's template default (`MainActor`) conflicts with SwiftData's iCloud sync.
- **The app freezes and Xcode highlights a line:** the debugger has paused it on an error. Copy the message, then stop with ⌘. (or quit Xcode if that doesn't work).
- **The menu bar icon doesn't appear:** it may be hidden behind the MacBook notch, or blocked in System Settings → Menu Bar.

## Tests

`swift test` from the repo root, or open `Package.swift` in Xcode and press ⌘U.
