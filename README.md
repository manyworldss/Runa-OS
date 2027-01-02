<img src="Design/AppIcon/AppIcon.appiconset/mac-256.png" width="96" alt="">

# Runa

**Runa helps you remember what you'd forget, and finds time to do it.**

An iPhone app, in testing on TestFlight.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/screenshots/hero-night.png">
  <img src="Docs/screenshots/hero-day.png" width="100%" alt="Three iPhones. In the middle, Today says Maya's birthday is on Saturday. Got a gift yet? On the left, the week, with Friday the heavy day. On the right, a list said out loud, sorted into three to-dos.">
</picture>

## What it does

| It remembers with you | Say it all at once |
|:---:|:---:|
| <img src="Docs/screenshots/plan.gif" width="300" alt="Tapping Plan it gives the gift a time. Then Week opens, and the open to-dos are laid across the days."> | <img src="Docs/screenshots/say.gif" width="300" alt="Talking to Runa. Each to-do shows up as it's said, then all three are added with one tap."> |
| A birthday brings up the gift, and a trip brings up packing, with a time that's free. | Say the whole list. Runa sorts it on your phone, and you check it before it's added. |

| See a heavy day early | Lay out your week | "Not now" is fine |
|:---:|:---:|:---:|
| <img src="Docs/screenshots/week.png" width="240" alt="Week. The title says One heavy day: Friday. Each day is a line with its events, its hours and how full it is."> | <img src="Docs/screenshots/runway.png" width="240" alt="A draft of the week. Five to-dos over three days, each with a time, and a button to add them all."> | <img src="Docs/screenshots/not-now.png" width="240" alt="The choices under Not now: Just 30 minutes, Another time, Ask me tomorrow, I'm good, drop it."> |
| Your to-dos count along with your calendar. | Every open to-do gets a time. It's a draft until you tap. | Half an hour, another time, tomorrow, or drop it. |

Your calendar is read on your phone and isn't sent anywhere. There's no account, no ads and no tracking. (One trial is different: asking Google's Gemini for help. It's off, it only works with a key of your own, and it shows you what it sends. [How it works](Docs/Reference.md#trial-asking-gemini-what-you-might-have-forgotten).)

## Five themes, day and night

<img src="Docs/screenshots/themes.png" width="100%" alt="Today in Runa's five themes, by day on top and by night below: Nightfall, Blue Hour, Daybreak, Golden Hour and Eclipse. Each has its own engraved picture.">

They're drawn like an old printed almanac: a page in one colour, a second colour for what's soon, and a picture for each. The sun or moon climbs as your next thing gets close. In Eclipse, which is black and white with one ring of colour, the moon covers the sun.

<img src="Docs/screenshots/themes-talking.png" width="100%" alt="Talking to Runa at night in each of the five themes. The words you say appear under the theme's picture, with a sun, a moon or an eclipse above them.">

While you talk, the picture moves with your voice, so you can see it's hearing you.

<sub>These are real screens from the app. The week in them is made up, and the waits in the films are cut short.</sub>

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
