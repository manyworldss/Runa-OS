# Picking up Runa on the Mac

For a new Claude session in Terminal on the owner's Mac. Until Dec 30 the work was done in a cloud session, which can't build an Apple app. From here on it's done on the Mac. Update this file when something in it stops being true.

## Read first

1. `CLAUDE.md`: what Runa is, your role, what's off limits.
2. `Design/Decisions.md`: the newest entries at the top, and the table of feedback at the bottom.
3. `Testing/Plan.md`: row 38, what's in the next build and what to check.
4. `Testing/MacCheck.md`: how to build and test. Its line "don't change any code" was for a session that only tested. You can fix what you find. Its other limits still hold.

## Working with the owner

- They lead the creative side and make the product decisions: what Runa says, names, privacy, pricing. Engineering calls are yours; write them down in `Testing/Plan.md`.
- Saying something isn't always asking for it. Push back when an idea is weak or too much right now, say why, and put it under Parked in `Design/Decisions.md`. Fix bugs without being asked.
- Every decision rests on research or on feedback, and gets written down the day it's made. They have to be able to defend it in an interview. Explain a study in plain words the first time it comes up.
- It's their first app. Say what to do next and what to skip.
- They often dictate. Keep replies short and plain. Give one step at a time, and say in a few words what's happening during long work.
- **Ask every time before:** changing the build number, uploading to TestFlight, installing on their iPhone, putting pictures on GitHub, or deleting anything you didn't make.
- This project is public on GitHub. Nothing that says who anyone is, no real to-dos or calendar events, no keys. The Gemini key is only ever typed into the app.

## Where to work

- Work in this fresh copy (`~/Runa-Claude`), on `claude/runa-os-ideation-o96mc1`. Commit and push there. No force-push, no pull request unless asked.
- `~/Runa-OS` is the owner's own copy, with an uncommitted build number (37). Leave it alone.
- The project file says build 24 on purpose. The real number is only set when a build goes out. The next one is 38.
- The Mac has 8 GB of memory. One Xcode build at a time, and stop only what you started.
- Core tests: `swift test --parallel`. Walks through the app: `Testing/Walk/walk.sh`.

## Where things stand (Dec 30)

- **On the owner's phone:** build 37.
- **Built and tested in the simulator:** everything up to `274f701`. That includes the new Today, which opens with a few sentences on where you are and what matters now.
- **Written, and its core tests pass, but not yet known to build in Xcode:**
  - Eclipse's three colors: green on your feet, blue to get done, rose for somebody.
  - The small sun at the top of Today in Eclipse, picked by the owner from four. Its rays grow as you handle things (`SkyMark` in `App/Views/OpeningView.swift`).
  - "Call bank" and "Call the bank" count as one to-do (`Todo.repeated`).
- The owner started `Testing/MacCheck.md` in another Terminal chat on Dec 30. Ask what it found before building again, and make sure it's finished.
- **Saved data:** no field was added or removed since build 37, so iCloud needs nothing.

## Next, in this order

1. Get it to build, look at the sun day and night, and run the walks in `Testing/MacCheck.md`.
2. The empty space at the bottom of Worth knowing (Week). The owner saw it on build 37; look at it in the simulator first.
3. Fix what's broken. No build goes out with something we know is broken.
4. Ask for a yes to set build 38 and upload it, for the owner only.
5. They use it for a week and write down each time Today leads with the wrong thing. **Don't add features before that.** After it: nudges you can answer from the Lock Screen.

Before anybody else gets a build: take the Gemini trial out (`OutsideTrial.isIncluded`), and add one screen that says who your data goes to and asks first.

## Waiting on the owner

- Does a rose line under something you missed feel like being told off?
- Does voice work in build 37?
- Sparemind as a name. No rush.
- Has Apple answered about the Small Business Program?
- How should finishing a to-do feel?
