# Developing Runa

How the code is laid out, how to build it, and what to do before each TestFlight build. What Runa does and why is in the [README](../README.md) and [Reference.md](Reference.md).

## Layout

```
App/                 the iPhone and Mac app (SwiftUI, SwiftData)
Sources/RunaCore/    the rules, no UI: load, insights, when to ask, the day line, to-dos, quick add
Shared/              code shared with the widget
Widgets/             Home Screen and Lock Screen widgets (iPhone)
Tests/RunaCoreTests/ tests for RunaCore
Runa/                the Xcode project
Design/AppIcon/      the icon: make-icon.js draws it and writes every size, the launch
                     screen's tile, and flat layers for Icon Composer
```

The Xcode project compiles `App/`, `Sources/RunaCore/` and `Shared/` directly. `Package.swift` exists only for `swift test` (it also builds `Shared/Palette.swift`, so the colours can be tested). Targets: iOS 17 and macOS 14.

## First-time setup

Open `Runa/Runa.xcodeproj`. Everything is configured except what needs your Apple account:

1. **Signing & Capabilities → iCloud:** tick **CloudKit** and the container `iCloud.com.runaOS.Runa`, and **Key-value storage** (the entitlements already ask for it; tick it if Xcode shows a signing error).
2. **Push Notifications** (and on the Mac, **Background Modes → Remote notifications**), so each device hears about changes from the other.
3. Check **Background Modes → Background fetch** is ticked on iPhone. That's what keeps notifications current while Runa is closed.
4. Run on the Mac (**My Mac**, ⌘R) or on an iPhone (turn on Developer Mode first). Both devices need the same iCloud account.

The widget target and the App Group `group.com.runaOS.Runa` are already set up. To try a widget, open Runa once, then add it from the Home Screen.

**Testing background refresh:** run on the iPhone from Xcode, put Runa in the background, then choose **Debug → Simulate Background Fetch**.

## Before each TestFlight build

TestFlight uses iCloud's **production** database, which only changes when you deploy. After adding or changing anything that syncs (a `@Model`):

1. Add the type to `RunaApp.syncedModels`.
2. Run a debug build with `-initializeCloudKitSchema YES`. On the Mac: `Runa.app/Contents/MacOS/Runa -initializeCloudKitSchema YES`. It prints `Runa: CloudKit schema initialized` and quits. It uses an empty store, so it never touches your to-dos. The Mac is the better place: a debug build on an iPhone replaces the TestFlight one.
3. In the [CloudKit Console](https://icloud.developer.apple.com): Development → **Deploy Schema Changes**.

**Waiting:** nothing. Last deployed Dec 31, for build 39: `makeTimeData` on `TodoEntry`. Before that, Dec 27, for build 37: `listData`, `runwayTag` and `noRush` on `TodoEntry`.

Skip this and testers' new data silently won't sync. Fields in production can never be removed or renamed.

## If something goes wrong

- **"iCloud sync is off on this device":** the iCloud container isn't ticked. Runa still works on that device alone.
- **Errors about "main actor" or "actor isolation":** keep **Default Actor Isolation** set to `nonisolated`. The newer `MainActor` default conflicts with SwiftData's iCloud sync.
- **No calendar prompt on the Mac:** System Settings → Privacy & Security → Calendars, turn Runa on, reopen Runa.
- **No menu bar icon:** it may be hidden behind the notch, or blocked in System Settings → Menu Bar.

## The pictures on GitHub

They're Runa itself in the simulator, with a made-up week (`App/PictureWeek.swift`, debug builds only). Take them again whenever the look changes. Install a debug build on a simulator, then:

```
zsh Tools/Pictures/take.sh <simulator id> <raw folder>
zsh Tools/Pictures/film.sh <simulator id> <raw folder> testShow plan
zsh Tools/Pictures/film.sh <simulator id> <raw folder> testShowVoice say
python3 Tools/Pictures/make.py <raw folder> <finished folder> Runa/Runa/Fonts stills
python3 Tools/Pictures/make.py <raw folder> <finished folder> Runa/Runa/Fonts films plan:15:29-50 say:12:15-23,34-35,37-39,43-46
```

`take.sh` takes every screen in every theme, `film.sh` records a tap-through from `Testing/Walk`, and `make.py` puts them in phones (it needs Pillow and imageio-ffmpeg). The numbers after a film are the seconds to keep, and they change with every recording. Look at each one before it goes up: real names and plans never go in a picture.

## Tapping through Runa

`Testing/Walk` taps through the app the way a person would. Install a debug build on a simulator, then name the ones to run:

```
zsh Testing/Walk/walk.sh <simulator id> testTheTopOfToday testAnotherTime
```

To look at one state of Today without tapping, launch with `-RunaPictures YES -RunaNow "2027-01-14 17:40" -RunaOpen opening:plan` (or `done`, `later`, `ways`, `undo`, or a number to bring that one up). `Tools/ReadCheck` asks the phone's own AI what matters at seven moments of the same week, on a Mac.

## Tests

`swift test` from the repo root, or open `Package.swift` in Xcode and press ⌘U.

