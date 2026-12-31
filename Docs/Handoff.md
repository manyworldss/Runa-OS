# Picking up Runa on the Mac

For a new Claude session in Terminal on the owner's Mac. The work is usually done in a cloud session that reaches this Mac when it's awake. This is for when it can't. Update this file when something in it stops being true.

## Read first

1. `CLAUDE.md`: what Runa is, your role, what's off limits.
2. `Design/Decisions.md`: the newest entries at the top, and the table of feedback at the bottom.
3. `Testing/Plan.md`: the newest row, what's in the latest build and what to check.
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
- The project file says build 24 on purpose. The real number is only set when a build goes out. The last one uploaded is 38, so the next one is 39.
- The Mac has 8 GB of memory. One Xcode build at a time, and stop only what you started.
- Core tests: `swift test --parallel`. Walks through the app: `Testing/Walk/walk.sh`.

## Where things stand (Dec 30)

- **On TestFlight, for the owner only:** build 38, uploaded Dec 30 from `31e4b23`. Tested in the simulator. `Testing/Plan.md`, row 38, says what's in it:
  - Today opens with a few sentences on where you are and what matters now.
  - Runa starts in Eclipse, with its three colors and the small sun whose rays grow as you handle things (`SkyMark` in `App/Views/OpeningView.swift`).
  - "Call bank" and "Call the bank" count as one to-do (`Todo.repeated`).
- **Not tested:** a real phone, VoiceOver, Reduce Motion, and what Gemini writes with the owner's key.
- **Saved data:** no field was added or removed between builds 37 and 38, so iCloud needs nothing.

## Next, in this order

1. They use build 38 for a week and write down each time Today leads with the wrong thing. **Don't add features before that.**
2. Fix what's broken. No build goes out with something we know is broken, and each upload needs a new yes.
3. After that week: nudges you can answer from the Lock Screen.

Before anybody else gets a build: take the Gemini trial out (`OutsideTrial.isIncluded`), and add one screen that says who your data goes to and asks first.

## Waiting on the owner

- By day in Eclipse, the sun is rose once everything's handled, and rose also means somebody's at the other end. Keep it, or make it black?
- Does a rose line under something you missed feel like being told off?
- Does voice work on a real phone, in build 38?
- Sparemind as a name. No rush.
- Has Apple answered about the Small Business Program?
- How should finishing a to-do feel?
