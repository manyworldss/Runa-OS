<img src="Design/AppIcon/AppIcon.appiconset/mac-256.png" width="96" alt="">

# Runa

**Runa helps you remember what you'd forget, and finds time to do it.**

An iPhone app, in testing on TestFlight.

| Say it | See your day | Give it a time |
|:---:|:---:|:---:|
| <img src="Docs/screenshots/voice.png" width="240" alt="Runa listening. Three to-dos it heard are listed: an essay due Friday, groceries tomorrow, call the bank."> | <img src="Docs/screenshots/today.png" width="240" alt="Today. The title reads Packed morning, busy afternoon, light evening. Below it, Runa suggests groceries at 7 PM."> | <img src="Docs/screenshots/runway.png" width="240" alt="Week. Five to-dos laid out across four days as a draft, with a button to add them all."> |

## What it does

- **Remembers with you.** A birthday on your calendar brings up the gift. A trip brings up packing. Each comes with a time that's free.
- **Takes a whole list out loud.** Say it the way you'd say it, and Runa sorts it into to-dos on your phone.
- **Shows a heavy day early.** Your to-dos count along with your calendar, so you see it before you're in it.
- **Lays out your week.** Runway gives every open to-do a time, as a draft. Nothing goes on your calendar until you tap.

Your calendar is read on your phone and isn't sent anywhere. There's no account, no ads and no tracking. (One trial is different: asking Google's Gemini what you're forgetting. It's off, it only works with a key of your own, and it shows what it would send first. [How it works](Docs/Reference.md#trial-asking-gemini-what-youre-forgetting).)

## Why it was made

A calendar shows where you have to be. It doesn't show the gift, the groceries or the call you keep putting off, so a day can look open and still be too full. A to-do list has the opposite problem: it shows everything you have to do, and has no idea when you'll have time.

Runa puts the two together. It's also a research project in human factors, the study of how people work with the tools around them.

## The research behind it

| What research found | What Runa does with it |
|---|---|
| Deciding *when* you'll do something makes you much more likely to do it (Gollwitzer, 1999). | Suggests a time for every to-do. |
| People use the things around them to remember for them, like a note on the door (Risko & Gilbert, 2016). | Brings up the gift, the packing or the prep while there's still time to do it. |
| Making a plan for an unfinished task helps you stop thinking about it (Masicampo & Baumeister, 2011). | In the evening, helps you find a new time for what's left. |
| Deciding ahead what you'll do when something gets in the way helps you keep going (Sniehotta et al., 2005). | Gives "Not now" somewhere to go: half an hour, another time, tomorrow, or drop it. |
| A workload feels heavy when the time you need gets close to the time you have (Hendy, Liao & Milgram, 1997). | Calls a day light, steady or heavy by comparing the two. |
| People stop checking a helper that's usually right (Parasuraman & Manzey, 2010). | Shows you what it heard or planned, and adds nothing until you tap. |
| Interruptions cost attention, and the wrong moment costs more (Adamczyk & Bailey, 2004). | Keeps notifications few and optional. No streaks, no badges. |

## More

- [Every feature, rule and source](Docs/Reference.md)
- [Design decisions, and why](Design/Decisions.md)
- [Building the app](Docs/Developing.md)
- [Getting to the App Store](Docs/AppStore.md)
