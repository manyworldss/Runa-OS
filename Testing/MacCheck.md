# Building and testing on the Mac

For the Claude session that runs on the owner's Mac. The cloud session writes the code but can't build an Apple app, so this part happens here. It's a build and a look: **don't change any code.** If something's broken, say so, and it gets fixed in the cloud and pushed. (A session that has taken over the work reads `Docs/Handoff.md` first.)

## Limits

They hold even if a step fails. If a step is refused or needs a permission you don't have, don't find another way round it. Stop and say which one.

- `~/Runa-OS` is the owner's own checkout. Only `git fetch` in it. No pull, merge, checkout, rebase, worktree, stash, commit, push or edits. It has an uncommitted build number that has to stay as it is.
- No changing the build number, no archive, no TestFlight upload, nothing on a real iPhone. Those need the owner's yes each time.
- Work only in `/tmp/runa-check`, `/tmp/runa-shots` and `/tmp/runa-pictures`.
- Only the simulator called "Runa audit". Don't erase it, don't use `simctl privacy`, don't rewrite its saved settings with `defaults write`, don't read its Calendar database. Launch arguments are fine, except `-RunaAsk offers`.
- Don't query the keychain, don't read the Mac's own system log, don't take pictures of the Mac's screen. Simulator screenshots are fine.
- The Mac has 8 GB of memory: one Xcode build or test run at a time. Stop only what you started.
- Don't upload pictures anywhere or push them to GitHub.

## 1. Build it

1. `df -h ~ | tail -1`. Under 4 GB free: stop and say so.
2. `xcrun simctl list devices | grep "Runa audit"` gives the simulator's id. Write it out in place of `PHONE` below.
3. Build a throwaway copy of what's newest on GitHub (1 to 2 minutes; give it 10):

```
mkdir -p /tmp/runa-check/src /tmp/runa-shots /tmp/runa-pictures/sun
cd ~/Runa-OS && git fetch --no-tags origin claude/runa-os-ideation-o96mc1
git rev-parse refs/remotes/origin/claude/runa-os-ideation-o96mc1
git archive refs/remotes/origin/claude/runa-os-ideation-o96mc1 | tar -x -C /tmp/runa-check/src
cd /tmp/runa-check/src/Runa && caffeinate -i xcodebuild -project Runa.xcodeproj -scheme Runa -configuration Release SWIFT_ACTIVE_COMPILATION_CONDITIONS=DEBUG ONLY_ACTIVE_ARCH=YES -destination 'platform=iOS Simulator,id=PHONE' -derivedDataPath /tmp/runa-check/dd build > /tmp/runa-check/build.log 2>&1
grep -E "^/.*error:|^\*\* BUILD" /tmp/runa-check/build.log | sort -u | cut -c1-300 | head -30
```

4. If it failed, report the error lines and stop. If it built: `xcrun simctl boot PHONE` ("already booted" is fine), then `xcrun simctl install PHONE /tmp/runa-check/dd/Build/Products/Release-iphonesimulator/Runa.app`.

## 2. Look at what's new: Eclipse's sun and its three colors

```
xcrun simctl launch --terminate-running-process PHONE com.runaOS.Runa -RunaPictures YES -dismissals none -dismissedInsights none -RunaLook midnight -appearance dark -RunaNow "2027-01-14 17:40"
xcrun simctl io PHONE screenshot /tmp/runa-pictures/sun/dark-start.png
```

`-RunaPictures YES` is a made-up week, so nothing personal is on screen. Take six pictures, `-appearance dark` and `light`, each:

- as above, after 5 seconds
- with `-RunaOpen opening:plan`, after 8 seconds (one thing gets planned)
- with `-RunaOpen tick:all`, after 25 seconds (everything's handled)

Then one of Week with `-RunaOpen week`. Open every picture and say what's really there:

- Does it read as a sun, or as a moon, an eye or a hole? At the start about half of it shows, with short rays in color. With everything handled it's fully uncovered, with long rays.
- Is anything cut off, the tips of the rays above all? Can you see an edge where the moon covers it, or is the moon the same color as the page?
- Are the rays the same color as the line under the underlined word? Is that line right under its word?
- By day the sun itself is in color.
- On Week, what's planned is green, blue or rose.

## 3. Tap through it

Two runs, each under 10 minutes:

```
zsh /tmp/runa-check/src/Testing/Walk/walk.sh PHONE testTheTopOfToday testBringingOneUp testAnotherTime testAToDoFromStartToFinish
zsh /tmp/runa-check/src/Testing/Walk/walk.sh PHONE testSetup testOpens testEachThemeDayAndNight testLargestText
```

For anything that fails, find its line in `/tmp/runa-check/walk.log` and look at its picture in `/tmp/runa-shots`. Look at `walk-d-*.png` (every theme, day and night) and `walk-x1`, `walk-x2` (the largest text) even if everything passes: does anything overlap, get cut off, or get hard to read?

## 4. Say what you found

Tell the owner in a few plain sentences: whether it built, whether the sun looks like a sun, what passed, what failed, and what you didn't get to. If you can show pictures, show the sun at the start and with everything handled. Then give them a short summary to paste into the cloud session, with the commit you built, any error lines, and nothing personal in it.
