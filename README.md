# Runa

A Mac menu bar app that learns your rhythm: how long your tasks really take, how hard they really are, and when you handle hard work best.

This is **Runa v0**, a task timer for collecting that data. There's no AI yet.

## What v0 does

1. **Before a task:** name it, pick a type, estimate the minutes, and predict how hard it will be (1–5).
2. **During:** the menu bar shows whole minutes elapsed (not ticking seconds, which would pull your attention). The panel shows the full timer, which turns gold once you pass your estimate.
3. **After:** confirm the minutes (fix them if you forgot to stop), and rate how hard it actually was (1–5).

Your earlier difficulty guess is hidden while you rate, so it can't anchor your answer. Once 5 tasks are rated, Runa shows how your estimates compare with reality.

## Your data

Everything stays on your Mac, in a folder you choose (default `~/Library/Application Support/Runa`, which needs no permission prompt):

- `tasks.csv` is the source of truth: one row per task.
- `Days/YYYY-MM-DD.md` is a readable page per day, regenerated from the CSV.

Point the folder at the `Data` folder of your **Runa Research** Obsidian vault (footer → **Change…**), and each day appears in Obsidian automatically. If the new folder is empty, your existing tasks are copied there. If the vault is in Documents or iCloud Drive, macOS may ask once for permission. Answer it, because Runa waits until you do.

CSV columns: `id, date, start_hour, category, name, estimate_min, difficulty_before, start, end, actual_min, difficulty_after, difficulty_gap, time_ratio`. `difficulty_gap` is after minus before (negative = easier than expected). `time_ratio` is actual ÷ estimate.

## Build and run

Requires macOS 14+ and Xcode 15+.

**Xcode:** open `Package.swift`, choose the **Runa** scheme and **My Mac**, press ⌘R. A circled R appears in the menu bar.

**Terminal:** `swift run Runa` from the repo root.

**Tests:** ⌘U in Xcode, or `swift test`.

If typing in the panel doesn't work when run from Terminal, run it from Xcode instead. Unbundled command-line apps sometimes can't take keyboard focus; packaging Runa as a proper `.app` is a later step.

## Layout

```
Sources/RunaCore/   pure logic, no UI: TaskRecord, CSV storage, Calibration, DaySummary
Sources/Runa/       the menu bar app (SwiftUI)
Tests/RunaCoreTests/
```
