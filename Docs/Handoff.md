# Working on Runa from a Mac

For a coding session in Terminal on a Mac. Update this file when something in it stops being true.

## Read first

1. `CLAUDE.md` and `AGENTS.md`: the rules.
2. `Design/Decisions.md`: the newest entries at the top.
3. `Testing/Plan.md`: the newest rows, what's in the latest build and what to check.
4. `Testing/MacCheck.md`: how to build and test.

## Where to work

- Branch `claude/runa-os-ideation-o96mc1`. No force-push, no pull request unless asked.
- The project file says build 24 on purpose. The real number is only set when a build goes out. The last one uploaded is 38.
- One Xcode build at a time.
- Core tests: `swift test --parallel`. Walks through the app: `Testing/Walk/walk.sh`.
- Ask first before changing the build number, uploading, installing on a phone, putting pictures on GitHub, or deleting anything you didn't make.
- Comments, documents and commit messages say what changed and what helps maintain it. No quotes, nothing personal.

## Where things stand (Dec 30)

- **On TestFlight:** build 38, from `31e4b23`. Row 38 in `Testing/Plan.md` says what's in it.
- **Not tested:** a real phone, VoiceOver, Reduce Motion, and Gemini's real answers.
- **Saved data:** no field was added or removed between builds 37 and 38, so iCloud needs nothing.

## Next, in this order

1. A week of using build 38, with a note each time Today leads with the wrong thing. No new features before that.
2. Fix what's broken. No build goes out with something known to be broken.
3. Nudges that can be answered from the Lock Screen.

Before anybody else gets a build:

- Take the Gemini trial out (`OutsideTrial.isIncluded`).
- Add one screen that says who your data goes to and asks first.
- Teach voice in setup (`Design/Decisions.md`, "Setup teaches voice").
