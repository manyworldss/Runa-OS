# Design decisions

Why Runa is the way it is. Newest first. Each one says what was decided, why, what else was on the table, and what would change our mind. Started Dec 22, 2026; the older ones are filled in from `Testing/Plan.md`, which has the build-by-build detail.

**Adding one:** write it the day it's decided, in the same commit as the change. If a person's feedback caused it, put the feedback in the table at the bottom and link the two. No names, emails or anything else that says who someone is: this file is public.

**Say what each one rests on:** a study, feedback, our own use, or a guess. All four are allowed. Passing one off as another isn't.

**Keep it to the change.** What changed, why, and what helps somebody maintain it. No quotes, nothing personal.

**New ideas** go under *Parked* until there's a reason to build them.

## Decisions

### Runa brings it up, and nobody has to ask · Jan 2

- **Decided:** the **What am I forgetting?** card is gone from Today. In the trial, the AI looks by itself: two days back, two weeks ahead, and one-off events up to two months out. What it finds comes up as a question with a reason, "Have you booked your flights? Design conference, Austin on Feb 17."
- **Why:** you only ask what you've forgotten when you already suspect something. Remembering to do a thing later is easier when something brings it up at the right moment (McDaniel & Einstein, 2000), so the button had the work the wrong way round.
- **Past, present and future:** just after an event there can be something to send back or say thank you for. The top of Today is now. Two months is there because travel is booked weeks before.
- **Few, and only good ones.** Three at most, two on Today. Each has to pass five checks: an event calls for it, it isn't on your list or calendar, forgetting it costs something, there's still time, and you haven't answered it before. None is a good answer.
- **Runa can't know if it's done,** so it asks. **All set** is the first button. Until you say yes, it isn't a to-do, and it never moves something you wrote down.
- **No time after 9 PM** is offered for these. Without a better one, it goes on your list with no time.
- **One switch.** It used to be one to ask and one to help. The switch's own text now says everything that's sent, and turning it on is the yes. **See what's sent** is only in Settings.
- **What it rests on:** McDaniel & Einstein for the timing; feedback for taking the button away. That two months and three questions are the right numbers is a guess.
- **How we'll know:** how many get **All set** or ×. If most do, it's asking about things people hadn't forgotten.

### The sun opens a short menu · Jan 2

- **Decided:** tapping the sun on Today opens a card under it with how your week looks, up to three questions, and quick things to do (times for your open to-dos, get ready for a trip). Nothing to type.
- **Why:** the nudges come up by themselves, one at a time. The sun is for when you want to see the rest. Sunflower's flower does this for email; ours is filled by what's on your calendar, so what's in it changes.
- **People have to know it's a button.** The sun and the date are one button with a small arrow, and the line under the date says what's inside ("3 things to check"). A picture alone doesn't look like something you tap (Norman, 2013).
- **Three at most,** because that's about what people hold at once (Cowan, 2001). No filled buttons: three equal things shouldn't each look like the main one.
- **What else was on the table:** the bottom right, by the thumb, like Sunflower. The microphone is already down there, and two round buttons side by side would compete.
- **What would change it:** people not finding it, or reaching for the bottom.

### An underlined name opens a card · Jan 2

- **Decided:** every name in the sentences at the top of Today is underlined, events too, and a tap opens a small card out of the name with what you can do about it.
- **Why:** an underline says "tap me". Until now a tap changed the sentence you were reading, which looked like nothing had opened.
- **At very large text** it opens as a page from the bottom, since the words don't fit in a card.

### One day is one list, with color · Jan 2

- **Decided:** the page you get from tapping a day in Week is one list in time order: events, your to-dos, work and free time. Each row has a picture in the color of its kind, its name, and its hours under it. What you tap is on the right: a circle for your to-dos, **Plan** for free time. Everything else is in the row's menu.
- **Why:** it was three lists with **Done** and **Take off** as plain words beside every row, so the buttons were louder than the names. Color helps people find something in a list when it means something (Christ, 1975). It's never the only sign: the picture and the words say the same (WCAG 1.4.1).
- **Outside Eclipse** the tiles are plain and only the icon has color. Amber that thin over a dark page turns brown.
- **Done became Close,** because Done is also what you say about a to-do.

### Voice can change what's on your list · Jan 2

- **Decided:** "I called the bank" ticks it off, "move the essay to Friday" moves it, and "take the gym off" removes it. New things and changes can be in one sentence.
- **It shows what it understood first** (Clark & Brennan, 1991). The card strikes the name through, or says the new day, and the button says what it will do: **Mark it done**, **Move it**, **Do all 2**. One Undo takes it all back.
- **Only when it's clear which one.** The AI picks from your list by number and the code checks the name was said. If it can't tell, it changes nothing.
- **What it rests on:** Clark & Brennan for showing it back. That people will talk about finishing things, and not only about new ones, is a guess.

### Setup's example uses Today's sun · Dec 31

- **Decided:** "How it works" shows the sun from the top of Today, large, instead of the day arc. It goes through three things: packing for a trip (green), a gift for a birthday (rose) and an essay (blue). Each is said, then gets a time. Once all three have one, the sun is clear and has no color: "That's everything for now."
- **Why:** the arc left Today on Dec 28, so setup was teaching a picture people wouldn't see again. An example only helps if it looks like the real thing (Carroll, 1990).
- **The colors mean what they mean on Today.** There's no legend. The icon and the line under the name have the same color as the sun, so it can be picked up by watching. Nothing depends on it: the words say everything (WCAG 1.4.1).
- **It says what Today would say.** The three lines are in `SetupExample`, and a test asks `Opening` for the same week and compares. If Today's wording changes, the test fails until the example does too.
- **In the other themes** it's that theme's own sun, as on Today.
- **What it rests on:** Carroll for the example. That people pick up the colors from it is a guess.
- **How we'll know:** the first testers are asked what the sun's color means, after a day with it. If most don't know, the colors aren't being learned here.

### A switch you can read in every theme · Dec 31

- **What was wrong:** the system's switch always has a white knob. Eclipse's accent at night is white, so a switch that was on was white on white. Nightfall's pale accent had a milder version of it.
- **Decided:** one switch for the whole app (`RunaSwitch`). Once it's on, the knob takes the color of the words on a filled button, which is already checked at 4.5:1 against the accent in every theme. Off is the system's own look.
- **What else was on the table:** a color for "on", like green. In Eclipse green means on your feet, and what you tap has no color.
- **What stays:** it's still the system's switch underneath, so sliding it, the tap you feel and the On/Off Labels setting work as people expect.

### No email for now · Dec 31

- **Decided:** Runa doesn't connect to email yet. It goes on the calendar, what you tell it, and Apple's Reminders once you turn that on.
- **Is the calendar enough:** for when you're free and what an event calls for (a gift, packing, getting ready), yes. For what people forget, no: most of that was never on a calendar. That part comes from saying it, so saying it has to stay quick.
- **How we'll pick the next source:** a diary study, which is writing something down when it happens instead of remembering it later. Each time something gets forgotten and Runa didn't bring it up: what it was, and where it was (the calendar, a text, an email, a letter, nowhere). Two weeks of that says what's worth connecting.
- **What's first in line:** Share to Runa, under *Parked*. You hand over one text or email yourself, so it needs no permission and covers part of what email would. After that, travel time for events with an address.
- **What would change our mind:** most of what's forgotten turns out to be in email.

### Making time for something · Dec 31

- **Decided:** something you want to keep doing, like a hobby you want to pick back up, is its own kind of thing in Runa. You say it once ("get back into painting"), pick how often and the best time, and Runa offers it when there's room. It was parked first; it's built now because it can't be judged from a drawing.
- **Goals and habits are two things here.** A goal with a finish and a date is already a runway. This is for what you want to keep doing.
- **How it works:**
  - It comes up in the same place as everything else, with a time, and never ahead of something with a day that could be done today. Those get their free time first, too, so on a full day it isn't what Today leads with. It's in **Also open** with its time, or its question.
  - Doing it notes the day and leaves it on the list. Its page has the last time, the next time and the dates. No streak, count or score.
  - A time that went by is a question: "Did you get to it?" **Not this time** is a full answer, and Runa looks again the next day.
  - After about four times as long as you asked for, with nothing noted, it asks once whether you still want time for it: keep looking, less often, or let it go.
  - One at a time. A second one sends the first to No rush with its dates kept, and the card says so before you add it.
- **It's for anything, and Runa works out which:** a hobby, a game, a side project, time with friends. It isn't a list of hobbies we thought of.
  - A line that says so plainly ("make time for", "get back into", "start … again") counts whatever comes after, as long as it isn't a chore.
  - A line that only says how often ("gaming once a week") has to sound like a hobby by itself. A chore taken for a hobby would never say it's late, which is the worse mistake.
  - Chores that come round (rent, laundry, medicine) and things with their own set time (a class, church, a club) stay as they were.
  - For everything else, **Make time for it** is in the menu when you hold a to-do that has no day.
- **Found by reading two months of it** (`swift run RunaAudit keeping`): when you ignored it, Today said the same line every free evening. Now it rests after it's been brought up: two days for once a week, one for twice, a week for now and then.
- **What it rests on:**
  - A plan with a time and a place helped people get to their goals, across 94 tests ([Gollwitzer & Sheeran, 2006](https://kops.uni-konstanz.de/entities/publication/2e749bfb-8533-437c-8203-7e788c910c5f)).
  - The help mostly goes away when people plan several goals at once ([Dalton & Spiller, 2012](https://ideas.repec.org/a/oup/jconrs/doi10.1086-664500.html)).
  - Missing one time didn't hurt a habit that was forming (Lally and others, 2010; [summary](https://www.ucl.ac.uk/epidemiology-health-care/research/behavioural-science-health/research/healthy-habits/science-of-habits)).
  - People who had their coloring counted colored more and enjoyed it less ([Etkin, 2016](https://www.fuqua.duke.edu/duke-fuqua-insights/etkin-counting-steps)).
  - We read summaries of these, not the whole papers. How many days it waits, and that an evening starts at five, are ours.
- **What it costs:** one new synced field, `makeTimeData`. Nothing new leaves the phone, and no new permission.
- **How we'll know:** something that kept getting put off gets done at least a few times in the first month, and nobody says it feels like a chore.
- **What would change our mind:** it gets "Not now" nearly every time. Then a free evening isn't what was missing.
- **Still to decide:** what it's called, whether it gets its own color, and whether the page can hold a picture of what you made.

### "Quick" puts a list on the Lock Screen · Dec 31

- **Decided:** a list you call quick ("quick grocery list: milk, eggs, bread") goes on the Lock Screen as soon as it's made. Every other list has a **Keep on the Lock Screen** switch on the card, before you add it.
- **Why not every list:** the Lock Screen is for what you're doing now, and iOS takes a list down after eight hours. A packing list for next week would be gone before the trip.
- **Why a switch as well as the word:** two people pick the same word for the same thing less than one time in five (Furnas and others, 1987). A word you have to know can't be the only way. The switch also shows what "quick" did, before it happens.
- **What stays:** one list at a time, only when you ask, and nothing from your calendar on it. A new quick list takes the place of the one that's there.
- **How we'll know:** quick lists get ticked off from the Lock Screen, and nobody has to take one off that they didn't want there.
- **What would change our mind:** people turning the switch on for nearly every list. Then it should start on.

### The same holiday shows once · Dec 31

- **What was wrong:** each account brings its own holiday calendar, and each spells the days its own way. Events were only matched by exact name and exact start and end, so one holiday showed once for each calendar.
- **Decided:** all-day events on the same days are one event if their names match without the spelling differences: the apostrophe, "Day", "(observed)", "(Regional Holiday)", and a few days with two names ("MLK Day"). Events with a time still have to match exactly, since two meetings can have close names.
- **Found while checking for more like it:**
  - Hiding a holiday brought up the next calendar's copy. Now it hides them all.
  - With a day that ends after midnight, tomorrow's all-day events showed today too.
  - Meetings that were called off, or declined, counted as busy time.
- **Known limit:** the list of days with two names is short and American. Two names that aren't on it still show as two.

### Setup teaches voice · Dec 30

- **Decided:** before anybody new gets a build, setup shows how to use voice. It's the button in the middle of the bar, on every page, and nothing explains it.
- **What's missing:** setup has a small mic beside its example. Nothing says to tap it, that you end with Done, or that you can say a list.
- **How (proposed):** one step where you do it once. Tap the mic, say something you need to do, tap Done, and see it on your list. One line under it says how to ask for a list. The microphone is asked for there, where the reason is on the screen. It can be skipped, and typing is always there.
- **What it rests on:** people learn software by doing something real with it, more than by reading about it (Carroll, 1990). Setup's example already leans on that.
- **When:** after a week of using voice on a real phone, so it teaches how voice ends up working.
- **How we'll know:** new people add something by voice on their first day without being told how.

### Nothing left, no color · Dec 30

- **What was wrong:** by day, Eclipse's sun turned rose once everything was handled. Rose means somebody's at the other end, so it said the opposite of done.
- **Decided:** it's black by day when nothing needs you. At night it was already white.
- **Checked:** black had looked like a hole when the sun was a plain disc. With its rays out it doesn't.

### "0 of 1 planned blocks" is gone · Dec 30

- **What was wrong:** with every to-do ticked off, Your week still said "This week: 0 of 1 planned block ended with the to-do done." That's a score, and we said on Dec 15 that Runa doesn't keep one. It was left over from the scorecard, which went earlier.
- **Decided:** the line looking back says what got done ("This week: 9 to-dos done"), or isn't there.
- **Kept, unseen:** Runa still notices which part of the day your planned work tends to get done in, and suggests those times more. That helps it plan, and nobody has to read a grade.

### Runa starts in Eclipse · Dec 30

- **The owner:** "I want eclipse to be the default base theme as well it looks so clean."
- **Decided:** somebody new sees Eclipse until they tap a theme, and it's the big one at the top of the themes in setup and in Settings. The screen while Runa opens is in its black and paper. Nightfall had that place from Dec 18.
- **Nobody's app changes color because they updated.** A theme you picked stays. Somebody already using Runa who never picked one was on Nightfall, and stays there.
- **Setup still asks.** Nothing is picked for you: people make things theirs partly to say who they are (Marathe & Sundar, 2011).
- **Why it's a good start:** what you tap is black or white, so the only color on the screen is the kind that says something: on your feet, to get done, or somebody at the other end. What most people see first should be the one that explains itself.
- **What it rests on:** the owner's taste. Most people never change what an app starts with, so this is the theme most will have.
- **Would change our mind:** first testers finding it cold or hard to read, or most of them picking something else in setup.
- **Left alone:** the purple app icon.

### "Call bank" and "Call the bank" are one to-do · Dec 30

- **Why:** the owner's screenshots of build 37 had to-dos on the list nearly twice. Runa only noticed when the name was exactly the same.
- **Decided:** a small word ("the", "my", "a"), a hyphen, an apostrophe or a full stop doesn't make a second to-do. Runa keeps the one you have and says it's already on your list.
- **Every other word, number and sign counts.** "Essay 1" and "Essay 2" stay two. Runa is for not forgetting: losing a to-do is worse than having it twice, so it doesn't guess that two names mean the same thing.
- **Not for Apple's Reminders.** There, finishing one finishes the other, so the names still have to match exactly.
- **Doesn't fix:** doubles already on somebody's list, or the same thing in different words ("Email Sam" and "Write to Sam").
- **Would change our mind:** anybody saying Runa told them something was on their list when it wasn't.

### Eclipse's moon is a sun you can recognize · Dec 30

- **The owner:** "Fix the moon then or let's decide what to do with it together." Then, after tapping through four versions side by side: "Sun."
- **What was wrong:** the small picture at the top of Today was meant to be a sun with the moon sliding off it as you handle things. The owner read it as a moon. If the person who asked for it can't tell what it's saying, nobody can.
- **Decided:** it has rays, in the color of what Runa is talking about. They grow as the moon moves off, and reach further for a moment when the last thing's handled. About half the sun shows even at the start, because a thin crescent is a moon again. By day the sun itself has the color: white doesn't show on paper, and black looked like a hole.
- **The other versions:**
  - *A moon that fills up.* The easiest to understand, but then it isn't an eclipse, and it wouldn't match the picture you see when you talk to Runa.
  - *A ring with a piece for each thing.* Says how many and what kind, but it's a lot to read that small, and it looks like a score. Runa doesn't score days.
  - *Leaving it as it was.*
- **Only Eclipse.** The other four already have a sun that comes up as you handle things, so now all five say the same thing the same way.
- **What it rests on:** the owner's reading of the old one, and their pick. One person.
- **Would change our mind:** ask the first testers what the picture means, before telling them. If most don't know, it's only decoration and it goes.

### Eclipse gets three colors, and each says something · Dec 30

- **The owner:** "For eclipse, more of those colored accents would be excellent. Also wow that moon you made that changes colors is awesome. The current design needs that and more color accents, just enough to add some depth to the design."
- **Decided:** the green, blue and rose from the moon's ring go into the rest of Eclipse, one for each sort of thing a to-do is.
  - **Green:** on your feet. Groceries, returning books, packing, the gym.
  - **Blue:** something to get done. Studying, bills, forms, and anything Runa can't place, since that's true of every to-do.
  - **Rose:** somebody at the other end. A call, an email, a gift.
- **Where it shows:** inside the icons, in the line under a name in the sentence, in the ring round the moon (its rays, since the entry above), and on Week in what you've planned. The ring takes the color of what Runa is talking about, so the moon and the underlined word match. Nothing that needs you, and the ring is white. The moon is a little bigger, in every theme.
- **Where it doesn't:** words, buttons and dates stay black and white. If everything has a color, none of it stands out. The Settings icon and the bar keep their rose.
- **Why by sort and not just spread around:** our test for motion is that it has to say something, or it goes. Color gets the same test.
- **What it rests on:** the owner's taste, first. Then [Christ, 1975](https://scilit.com/publications/17ff1ae4b164881a6f549402f006c1b5), who went through 42 studies of color on displays: color helped people find things better than black-and-white cues did, and how much depended on the task. We read later papers' descriptions of it, not the paper.
- **You never need the color:** the icon already says what the thing is ([WCAG 1.4.1](https://www.w3.org/WAI/WCAG21/Understanding/use-of-color): color can't be the only way to tell). The three also differ in how light they are at night, for anyone who doesn't see red and green apart.
- **The other four themes** keep their one light. They have color everywhere already.
- **The moon doesn't follow the clock** (the owner asked: "Should it be a sun during the day?", and agreed to leave that out). It already shows how much of what needs you soon is handled, and the phone shows the time right above it. A picture that followed both couldn't tell you why it changed.
- **Would change our mind:** rose under something that slipped. A call you missed has a rose line, because it's a call. If that reads as "you're late", people get another color. Runa never uses red to say late.

### Today is the opening, on the screen · Dec 28

- **The owner, on the prototype:** "This is what I want." So it's built, and it replaces what was on Today on iPhone.
- **What it is now:** a few sentences at the top, with one solid button. Under them: what else is open, what's coming up, and what can wait. Do something and the sentences rewrite themselves around it. The words that stay slide to their new place, so you can see it's the same thought and not a new page.
- **What went, and why:**
  - *The seven days across the top.* Week has them. Today's job is what matters now.
  - *Tonight's card and the big suggestion card.* Both were a second thing asking for an answer.
  - *The list of to-dos with a circle on each.* Tap one and it comes up to the top with its buttons, or hold it to tick it off. That's one more tap for something that isn't on top. We chose one place to answer over a circle on every row, and it's the first thing to change back if it annoys.
- **A time with a question mark** ("6:15 PM?") is one Runa is holding for it. No question mark means it's yours. A guess should look like a guess, and be cheap to turn down ([Horvitz, 1999](https://www.erichorvitz.com/chi99horvitz.pdf)): when a helper isn't sure, it offers instead of acting, and saying no takes one tap.
- **Only what needs you soon has a time beside it.** What can wait doesn't need one yet.
- **One kind of row for everything,** so names line up and so do times. Build 37 had three.
- **"Everything else can wait until it's over" is only for a test, a presentation or an interview,** and only when the name says so. The phone's AI had taken a white elephant at work for a deadline, and Today told you to forget the rest for it. Found on the test phone.
- **Rests on:** the owner's reaction to the prototype and to build 37, and our own judgment about what to take away. Nobody has lived with it yet.
- **Would change our mind:** a week on the owner's phone. If they keep going to Week to tick things off, the circles come back.

### The opening gets built, rules first · Dec 28

- **The owner, on the prototype:** "This is much much better."
- **Decided:** it goes into the app. The part that decides what matters is written (`Opening` in RunaCore). The screen isn't yet.
- **The rules can do more of it than we thought.** At the same moments of the made-up week, build 37's card led with the wrong thing at most of them. Plain rules that weigh what each thing is for, whether it slipped and what time is left before it now lead with the right one at all eight we tried. Eight moments we wrote ourselves is a small test, and a real week is messier.
- **So what the AI is for:** the connections rules can't see (slides for a board meeting, with no word in common), and saying it like a person would. It picks from what's pressing and writes two sentences.
- **What it says is checked a sentence at a time.** Every day and time has to belong to the thing that sentence is about, every name has to be one it was given, and it can't say something can wait when it can't. If anything is off, the rules' own sentences are shown. People stop trusting a helper after seeing it be wrong, even when it's usually right (Dietvorst, Simmons & Massey, 2015).
- **Changed with it:** within three hours of a test or an interview, nothing else is brought up. A birthday still counts on the day itself, until you see the person. Something that slipped gets the soonest decent day: a bank call missed on Tuesday had been offered the Wednesday after.
- **Rests on:** the audit, the owner's reaction to a prototype, and our own numbers (three hours, a day and a half), which are guesses.
- **Would change our mind:** a week on the owner's phone where it doesn't bring up one thing they had really forgotten.

### Privacy waits until other people use it, and the AI gets pushed further · Dec 28

- **The owner:** "How about we just worry about privacy when people are actually using it?... let's compare to what other apps are doing." And: "We need to push the AI even further... if this app isn't an AI powered app, it's just not going to be good."
- **Decided:** no more building or fixing privacy details while Runa is only on the owner's phone. In their own build, the AI can read the whole calendar, because an AI that can't see the dentist will offer you the dentist's time.
- **What the comparison says:** Sunflower reads whole inboxes, bills and health included. It hides none of it from the person. Its heavier AI work goes to Gemini, and it says so ([TechCrunch](https://techcrunch.com/2026/12/10/sunflowers-ai-email-app-is-designed-to-make-your-inbox-a-calmer-place/)).
- **The one thing that comes back later, before anyone else gets a build:** a screen that names who the data goes to and asks. Apple requires it when personal data goes to somebody else's AI ([App Review, 5.1.2(i)](https://developer.apple.com/news/?id=ey6d8onl)). It's one screen.
- **How we work, from the owner:** "I need help building something that makes sense, not just blindly building whatever... I'm asking you to build." So Claude says what to build next and what to skip, with why.

### Opening Runa: a prototype of one statement that answers back · Dec 28

- **The owner:** "It's okay, but I still don't feel like it's sending the right kind of nudges... As soon as you open [Sunflower], you see a summary of your inbox... It just feels a little bit more alive."
- **What we did first:** used build 37 as a stranger deciding whether to pay, at seven moments of the made-up week. "Got a gift yet?" was the first thing on screen at five of them, including 7:30 on the morning of a 9 AM midterm. On the birthday itself it opened with groceries.
- **Why:** the big card is one item picked from a queue by fixed rules and put in a template. Nothing reads the day as a whole.
- **The proposal, not decided:** the top of Today is two or three sentences on what matters now, what slipped and what can wait. Everything you do rewrites it, and the other times move. The AI writes it. Runa's rules hand it the facts and the times, and check every name and time before you see it, so it can't book two things at once.
- **Can the AI on the phone do it alone? No.** Shown the seven moments three times each with the choices shuffled, it picked the right thing 15 times out of 21 (`Tools/ReadCheck`). A bigger one has to write it: Gemini in the owner's build, Apple's private cloud for everyone else. Not tried yet.

### Every event has its name. No more "Private" · Dec 28

- **The owner:** "Why is labeling a workout as private? That's not private. And why even have private at all? That makes no sense."
- **They're right, and here's what happened.** Apple's on-device AI read each title and said whether it looked like a health or personal appointment. We had told it to say yes when it wasn't sure, so it said yes to a workout. We fixed the same thing for "Gym" on Dec 21 by adding a list of everyday words. A list can't hold every way people write a workout.
- **The bigger mistake was the label.** It hid your own event from you, on your own phone, behind your own lock. Nobody else was looking. The reason for it was real (health is sensitive), and the place was wrong: what matters is what leaves the phone, and what shows on the lock screen.
- **What the research says:** Nissenbaum ([2004](https://digitalcommons.law.uw.edu/wlr/vol79/iss1/10)) calls this contextual integrity. Information isn't simply private or public. It's fine or not fine depending on who it goes to. A dentist appointment on your own screen goes to nobody new. The same words sent to Google do.
- **Decided:** every event shows its own name, everywhere in the app and when Siri answers you. "Mark private" is gone from the menu.
- **What stays:** doctor's visits, therapy and medicine are never sent off the phone, never asked about, and no calendar event is named on the lock screen. If the AI gets one wrong now, you won't see it: the worst it does is leave a workout out of what Gemini reads. While the Gemini trial is on, you can hold an event and tap **Don't send to Gemini**.
- **Changes** the Dec 22 line that a private appointment is never named.

### Two things are never offered the same time · Dec 28

- **The owner, on build 37:** "If I have 2 events or 2 to-dos... it's recommending me to do 2 things at the same time. And if I choose the first time it's recommending, it's not reflecting that on the second thing."
- **What was wrong:** each to-do had one time Runa was holding for it, and those never clashed. But a to-do's page, "Push to…", Siri and Worth knowing each looked for any free time by themselves, and offered times already held for something else. Two events to get ready for did the same to each other.
- **Decided:** one list of the times Runa is holding, and every place that offers a time reads it. Take one, and the others move.
- **How we know:** a test sets up the clash, shows the old way offered the same time twice, and that the new way doesn't.

### You say when you're finished talking, and one voice hears both kinds · Dec 27

- **The owner:** "It just doesn't work. It crashes... It's expecting a list each time... it'll just cut off while I'm talking and start making a list of things." And: "How do we separate the two? Do we need two different voice assistants?"
- **The crash, found and fixed:** say something, tap its name to fix it, then tap Add without pressing return. Runa closed, every time. The card had emptied while the name was still open. We made it happen on the test phone first, read the crash report, fixed it, and ran the same steps again: no crash, and what you typed is what's added.
- **Two more ways it could have crashed or misbehaved, fixed but not seen happening:** headphones or a car connecting while you talk, and tapping Cancel while it's still getting ready, which could open the microphone afterwards. We haven't seen a crash report from the owner's phone, so we can't say which one they hit.
- **Why it cut people off:** Runa stopped by itself after 4.5 seconds of quiet. That was the third guess at the right number (2 seconds, then 4.5), and the owner was cut off each time. A pause to think and a pause because you're finished sound the same, so no number is right.
- **Decided:** you end it, with **Done**. After 3 seconds of quiet it says "Still listening. Keep going, or tap Done." It only stops by itself after 20 seconds of silence, or 45 in a noisy room with no new words. If Apple's listener stops on its own, another takes over and your words stay.
- **Why we can wait that long:** we played a voice with a 12-second gap in the middle of a sentence to the speech engine Runa uses. It waited, and wrote every word. The cutting off was ours.
- **One voice, not two.** Two buttons would mean deciding what kind of thing it is before you've said it. How Runa tells them apart:
  - **One thing** is the starting point, however many sentences. "I have to apply by September 4th. This is a tough task." is one to-do, by Sep 4. How it feels isn't part of its name.
  - **A list** when you say so ("here's a list of groceries", "grocery list") or say what it's for ("for the party we need...").
  - **Several to-dos** when you clearly name different things to do.
  - **You never have to say "list" first,** and nothing is sorted until you tap Done. The card always has the other reading one tap away: **It's one thing**, **Add as 4 to-dos instead**.
- **What it rests on:** the owner cut off on Dec 23, 24 and 27; our own check of the speech engine; and "user control and freedom" ([Nielsen, 1994](https://www.nngroup.com/articles/ten-usability-heuristics/)).
- **What we give up:** one more tap each time. Being cut off costs saying it all again.
- **What we don't know:** how it does in a real room, with a real voice and headphones. Only a phone can show that.

### The big card says why it's there · Dec 27

- **What happened:** somebody close to the owner picked up their phone on a quiet day. The biggest thing on Today was one to-do, and they couldn't tell why. To the owner it made sense: there's a deadline. The card never said so well enough.
- **How Runa picks it, plainly:** no AI. What you're in the middle of comes first, then what starts soon, then something an event needs, then the to-do with the nearest date that fits a free time. With an empty calendar, a to-do weeks away wins, because nothing else is there.
- **Done:** the card gives the reason next to the length. "By Jan 9, the next date on your list." "It's for today." "No date on it." When the date is a week or more away it says **Room to get ahead today**, where it said "Could fit today", so it doesn't read as urgent.
- **What Runa doesn't say:** that something is important. It knows dates and free time. It doesn't know what matters to you.
- **What it rests on:** this feedback, and [Lim, Dey and Avrahami, 2009](https://bibtex.github.io/CHI-2009-LimDA.html): people shown *why* a system did something understood it better and trusted it more. We read the abstract. One person isn't a pattern, so watch for it with the testers.
- **What we learned:** somebody who knows the to-do fills in the reason without noticing. A missing one only shows up with somebody new, so new people need to look at Runa before each build.

### For anybody, and it fits itself to you · Dec 27

- **The owner:** "I don't want it to be like an ADHD app or a techie app... I want it to feel like it molds to the person that needs to use it."
- **Decided:** Runa is for anybody who forgets things. It never says it's good for a group or a condition.
- **What fits itself to you today:** the parts of the day you finish things in, the kinds of hints you turn off, No rush, your theme. That isn't much. It's the biggest gap between what the owner wants and what's built.
- **The line we keep:** what Runa brings up changes with you. Where things are doesn't. In a lab study with 27 people, menus that rearranged themselves were slower than ones that stayed put, and most people preferred the kind they could set up themselves ([Findlater & McGrenere, 2004](https://www.cs.ubc.ca/labs/edapt/papers/findlater2004.pdf)).
- **Proposed, for the owner:**
  1. **One question in setup: "What slips your mind most?"** Birthdays, packing, appointments, bills, getting back to people. Tap any, or skip. Runa looks for those first, so it fits you on day one without guessing.
  2. **"This one matters",** the other end of No rush. You say it, and it wins the big card over a nearer date. Runa never decides it for you.
  3. **Let the AI work on what's behind a deadline, and not rank it.** For an application, that's what it takes: the résumé, who you need to ask, how long before the date. Get ready already does this for trips.
- **Not proposed:** an AI that decides what's important from the words. It would be guessing about your life, and a wrong guess is the biggest thing on the screen.

### Plain words first, exact words later · Dec 27

- **The owner:** "Right now we just need to use plain language as much as we can, and just be concise. And then later on, like exact phrasing before it releases."
- **Done, first pass:** 54 lines. Words a person wouldn't say are gone from the iPhone app: "model", "plain rules", "focus block", "free stretch". Where a line said two things and you only needed one, one went.
- **One word for one thing:** putting a to-do on your calendar is **Plan it** everywhere. It was "Block it" in one place.
- **Two lines weren't true enough.** "Not relevant: hide it" hides every event with that name, so it's now **Hide events with this name**. Full detail promised "how big each to-do is", which Runa stopped guessing on Dec 23.
- **The widget says it in words:** "Heavier than usual", not "1.3× your usual week".
- **The welcome line** is the owner's own from Dec 23: "Runa helps you remember what you'd forget, and finds time to do it."
- **What it rests on:** the owner's call, and [Nielsen Norman Group](https://www.nngroup.com/articles/how-users-read-on-the-web/), 1997: the same page tested 58% better at half the words. That was a website and one page, so it's a reason to cut, not a number to expect.
- **Still to do:** the 30 lines people see most, in the owner's words.

### No rush: on your list, never in your face · Dec 27

- **The owner:** "Maybe I need a new microphone... It's not that important, but at the same time, it's still worth having on there. It's just not something that I want popping in front of my face."
- **Decided:** a to-do can be **No rush**. It's kept on Week, in a group of its own at the bottom, folded shut with a count. Runa never brings it up: not on Today, in the morning note, in "What am I forgetting?", in Find times, on the widget, or in a notification. It isn't sent to Gemini in the owner's own build either.
- **How it gets there:** say it or type it ("a new headset at some point"), or pick it on the to-do's page, in its menu, or under Not now. Runa never decides that something isn't important. If you didn't say so, it asks nothing and leaves it as a normal to-do.
- **What takes it out:** a day or a time. Undo puts it back.
- **Why "No rush" and not "Not important":** "not important" is a judgment you'd have to make about your own things, and it reads a little like a scolding later. "No rush" only says when. The name is my pick, for the owner to change.
- **Why no levels** (high, medium, low): the day already says what matters now, and Runa works out the rest from your free time. Levels ask you to sort everything. This asks about one thing, once, and only if you want to.
- **What it rests on:**
  - The owner's own life.
  - [Zhu, Yang & Hsee, 2018](https://hub.jhu.edu/2018/05/31/meeting-deadlines-time-management-behaviors): in five experiments, people picked a task that felt urgent over one that was worth more to them. So a microphone placed beside a real deadline isn't harmless. It can win.
  - Ancker and others, 2017: doctors followed fewer reminders the more often the same ones came back. Every nudge about a microphone makes the next real one easier to ignore. That was doctors and medical alerts, so it's a neighbour of our case, not proof.
- **What we don't know:** whether people ever open the folded group again. A list nobody opens is a drawer.
- **Would change our mind:** if testers say they lost something in there, Runa could mention the group once, on a quiet weekend. That would be the owner's call.

### New names, and a ring of colour in Eclipse · Dec 27

- **The owner:** "I'm not feeling the names outside of Nightfall... Seed Time just sounds weird." And on New Moon: "I would add a little bit of slight color." After seeing red, blue and green side by side: "It would be nice if it's talking... if it flipped from the green to the blue to the red... Just that little outer ring part."
- **Decided:** High Tide is **Blue Hour**. Seedtime is **Daybreak**. Harvest is **Golden Hour**. New Moon is **Eclipse**. Nightfall stays.
- **Why these:** Nightfall is a moment when the light changes, so the others are too. All five are words people already know, and each says what its colours look like. Harvest and Seedtime only made sense if you knew about almanacs. The names are my picks, for the owner to change.
- **The colour:** Eclipse is still black and white. The thin ring round the covered sun is rose. While you talk it moves on to green, then blue, then rose, one step for every few words Runa hears.
- **Why the ring and nothing else:** it's the one part of an eclipse that has a colour, and it carries news: it only moves when Runa heard something ("visibility of system status", Nielsen, 1994). With Reduce Motion it changes without blending.
- **One thing it doesn't colour:** the day on your soonest to-do. Everywhere else that takes the second colour. Here it would be a red date, and red dates say "late", which Runa never does. It keeps its black or white tag.
- **What it rests on:** the owner's taste, and measured contrast (4.5:1 for the rose, by day and at night).
- **Nobody loses their theme:** the app saves an id, and only the label changed.

### The motion from the mockups goes in the app · Dec 27

- **The owner, on the four themes we turned down:** "Let's pull that beautiful motion that you added to those other designs... That's what I'm talking about when I say motion."
- **Decided:** the motion comes over, the designs don't. It works the same in all five themes.
- **What moves, and the question each one answers:**
  - **Only the words that changed move.** "Free until 2 PM" turns into "Free until 4 PM" and just the 4 PM changes. *What's different now?*
  - **The ring slides between days,** its front edge first, like something with weight. *Where did I just go?*
  - **A planned to-do flies to its day** at the top, and that circle fills as it lands. *Where did it go?*
  - **The voice panel opens out of the mic** and goes back into it. *Where did this come from?*
  - **A new theme spreads from where you tapped.** *What did I change?*
  - **The sun comes up once** when you open the app. *Is it ready?*
  - **The week draws itself** left to right, a day at a time. *Which way does time run?*
- **What it rests on:** when a picture blinked while it changed, people took a long time to find even a large change, and pointing at the spot fixed it ([Rensink, O'Regan & Clark, 1997](https://www2.psych.ubc.ca/~rensink/publications/abs.96.2.html); it's called change blindness). Swapping a whole sentence at once is that blink. Moving only the new words is the pointing. The study used photos, so whether it holds for a line of text is our guess.
- **The rules stay:** it has to show that something happened, it never makes you wait, and with Reduce Motion it fades instead.
- **Left out:** the split-flap letters, the needle and the dial. Those belonged to the designs we dropped.
- **Would change our mind:** the third day. Motion that's lovely on Monday can be slow on Thursday. If the owner starts tapping before something has finished, it's too long.

### The four themes get upgraded, not replaced · Dec 27

- **The owner, on the four new ones:** "They're pretty cool, and they're interesting, but I think Nightfall is pretty good. The Eclipse one is good, like as far as the scheme, and the animations are nice, but the other ones don't really fit with Runa... We can upgrade those instead of starting over."
- **Decided:** Signal, Fathom and Ridgeline are out. Eclipse's black and white goes to New Moon. Nightfall stays. All five have the same layout, type and icons again.
- **What we got wrong:** the new ones didn't fit because we changed the type and the layout. Those are what make Runa look like Runa. A theme can change the colour, the picture and how it moves.
- **Why the old four were weak:** at night they were all nearly the same black. Three of them had pastel buttons. Almost all shared one yellow as their second colour. And with thin lines only, a sea, a field and a sheaf of wheat looked like the same drawing.
- **What each one gets:** a dark page in a real colour at night, one strong colour to tap, a second colour that no other theme has, and flat tones behind the lines in its picture, like a print pulled several times.
  - **High Tide:** deep blue water in five layers, and a coral sun. The days fill up like water.
  - **Seedtime:** spring green, and rows of seedlings running to a yellow sun. They're taller when the sun is higher.
  - **Harvest:** wine red and orange, with a big gold moon behind the wheat.
  - **New Moon:** only black and white. The picture is an eclipse, which only happens at a new moon. The moon covers more of the sun as your next thing gets close. The days fill like the phases of the moon.
- **One thing works differently in New Moon.** The soonest to-do is marked by the theme's second colour everywhere else. With no second colour, "By tomorrow" sits on a small tag instead. The clock beside it stays, so it's never only colour that tells you.
- **Two small fixes on the way,** in Nightfall as well where it applies: the clock on the soonest to-do lost its hands at night, and in the other themes the icons were washed out by day.
- **What it rests on:** the owner's taste for the look. The contrast is measured: every word reaches the level for normal text in the accessibility rules ([WCAG 2.1, 1.4.3](https://www.w3.org/TR/WCAG21/#contrast-minimum)), on every theme, by day and at night. That flat tones make the pictures easier to tell apart is our guess.
- **Not checked yet:** a real phone in daylight. No tester has said anything about the themes.
- **The names in this entry changed the same day** (above): High Tide is Blue Hour, Seedtime is Daybreak, Harvest is Golden Hour, New Moon is Eclipse.
- **Would change our mind:** show five people the small pictures in Settings and ask which two look most alike. If they hesitate, the themes still aren't different enough. If nearly everyone stays on Nightfall, fewer themes is the better answer.

### Nightfall stays as it is, and the other themes start over · Dec 26

*Changed on Dec 27: the other four are upgraded instead of started over (above).*

- **The owner:** "I like the Runa theme and type. But some of the others are weak. Keep the base theme untouched while rewriting the other themes' names, colors, type, and feel." Then: "Push the boundaries of design and UX. Themes must be distinct!"
- **Decided:** Nightfall keeps its look, type and layout. High Tide, Seedtime, Harvest and New Moon get new names, colours, type and ways of moving.
- **Why they were weak:** all four were one design with a different tint. Same type, same corners, same icons, same picture.
- **What this loosens:** "Where things sit in Runa doesn't change" (below) still holds for Nightfall. The other four may have their own layout. That's my reading of "push the boundaries", for the owner to confirm.
- **What stays the same in every theme:** the facts, the steps, the menu, and what you tap on the right. A theme can change how your day is drawn, not how Runa works.
- **Next:** the owner picks from a mockup (under Parked). The app hasn't changed. A theme is saved under an id and not its name, so nobody would lose theirs.

### Runa keeps its layout; the type and the themes are what's in question · Dec 26

- **The owner, on "almanac tech":** "I do like it but it's not a fit for Runa. Runa looks good as is. My only concern is the themes and fonts."
- **Decided:** almanac tech is kept for a future project and stays out of Runa. Where things sit in Runa, and how big they are, doesn't change. Only type, colours, icons and the pictures are up for a new look.
- **What it rests on:** the owner's own taste. No tester has said anything about the fonts or the themes yet.
- **Next:** a mockup of today's Runa in graphite, signal orange and a little volt (under Parked). Nothing in the app changes until the owner picks something.

### The AI listens first, and one thing is one thing · Dec 26

- **The owner, on build 36:** "It's always looking for a list... Not everything is a list. Not everything requires a date and a time. It's just something you got to do." And: "We can't just have like a basic voice listener that just gets corrected by AI... It doesn't really need to say anything back. Maybe it just confirms, or maybe it'll ask a question or two if what you said doesn't make sense."
- **They were right, and it was our mistake.** The screen said "Say your list" and numbered each line as you talked. The rules cut at every pause, comma and "and". The AI was told to "list each thing" and "split it up". And our 70 test examples were nearly all lists, so the score looked fine.
- **Decided:**
  - **The AI reads all of it first and decides how many things you said.** It starts from one. Code no longer overrules it: it only takes out what you never said, and works out the days.
  - **The test for a second thing:** would it make sense on your list by itself? "Bring it to Theo's" wouldn't. "Call the bank" would.
  - **No day, no time, no problem.** Something said without a day goes on your list and that's the end of it. Before, Runa offered it a time.
  - **It can ask, in writing, on the card.** Only when what you said wouldn't make sense to you tomorrow: "Which guy?" Tap an answer, type one, or add it the way you said it. Never about a day or a time, and two questions at most.
  - **The listening screen shows your words and nothing else.** The stars stay (the owner likes them), one for every few words, so you can see it's hearing you. They no longer count to-dos.
  - **A list is when you say so,** or name three or more things to get.
- **What it did to the score:** 30 examples kept aside until the end, mostly one thing each. Build 36 got 17 right. This gets 28. The older 70 went from 65 to 69. All made up by us, and read by Apple's AI on a Mac.
- **What it rests on:** the owner's feedback, our own scores, and [Horvitz, 1999](https://www.erichorvitz.com/chi99horvitz.pdf): when a helper isn't sure what someone wants, it should ask, and weigh that against the cost of bothering them. So asking is there, and it's rare.
- **Which AI:** Apple's, on the phone, for everyone. Gemini in the owner's own build, once "Let Gemini help as I go" is on. Only Gemini asks questions for now. The phone's small AI would ask too often.
- **What we don't know:** how Gemini scores. `voicecheck gemini` measures it, and needs the owner's key.
- **Would change our mind:** two things often land as one. That's the mistake this makes easier, and "it cut mine in two" was the one people would notice more. A card with two things on it has "It's one thing".
- **Waits for the build after 36.**

### Every motion does a job · Dec 26

- **The owner:** "Make sure as you're building that you're adding in animations, like micro interactions... pretty but nice motion that kind of help guide the user and confirm things, and just kind of makes it feel more alive."
- **Decided:** motion comes with the build from now on, instead of waiting for later. The test from Dec 22 still holds: it has to show that something happened.
- **The five, and the question each one answers:**
  - **It lands.** What just arrived? Rows come in one after another, so you can count them.
  - **It glides.** Where did the thing I tapped go? "+ Sunscreen" moves from the suggestion to the list.
  - **The line runs.** Did my tick count? A line runs from the name into the circle, the same as on a to-do.
  - **The bar fills.** How far along am I? It sits on the line above the list, next to "3 of 5 left".
  - **The word is underlined.** What did the AI change? "Miami", when the phone wrote "my ami".
- **Nothing makes you wait.** A tap counts right away and the motion follows. On the Lock Screen the circle fills under your thumb, before Runa has woken up. With Reduce Motion on, things fade or are simply there.
- **What it rests on:** the owner's call, and three studies.
  - Moving pictures often teach no better than still ones. They look most useful for showing something change place or time, when the motion matches the change and is slow enough to follow ([Tversky, Morrison & Bétrancourt, 2002](https://hci.stanford.edu/courses/cs448b/papers/Tversky_AnimationFacilitate_IJHCS02.pdf)). That's why these show a change and nothing plays by itself.
  - When charts moved from one form to the next instead of jumping, people followed the change better ([Heer & Robertson, 2007](https://idl.uw.edu/papers/animated-transitions)). Those were charts, not lists.
  - People speed up as they get close to a goal they can see ([Kivetz, Urminsky & Zheng, 2006](https://business.columbia.edu/faculty/research/goal-gradient-hypothesis-resurrected-purchase-acceleration-illusionary-goal)). Those were reward cards, so the bar is a reasonable guess, not a proven one.
- **Small on purpose:** finishing the whole list gets no big moment. How finishing should feel is still the owner's to answer.
- **Would change our mind:** someone calls it slow, or waits for it to finish.

### Gemini helps where it takes understanding · Dec 26

- **The owner:** "I think we need to be like intentional about where we use our AI... we're going to use it to try to clean up if something is said the wrong way, or try to interpret things... not just 1 or 2 clicks. Like we're using it to make the app smarter."
- **The rule:** code does anything with one right answer. The AI does anything that takes understanding.
- **Three jobs, without a tap each time:**
  - **What you say.** It fixes words the phone misheard, and tells one list from several to-dos.
  - **What a trip or big event needs** that rules can't know, like a ride to the airport. Three steps at most.
  - **What to take** for that trip. Eight things at most.
- **Code checks every answer.** A fix has to sound like what was heard, and can't touch a day, a time or a number. A thing on your list has to be something you said. A step can't already be on your list, can't be medical, and Runa works out its day.
- **You see where it helped.** Its ideas have the ✦ mark, a fixed word is underlined, and everything it suggests can be crossed out.
- **If it's slow or offline, nothing breaks.** For voice, the phone's own AI starts at the same moment and is used if there's no answer in five seconds. For trips, it works ahead while you use Runa, so nobody waits.
- **Changes two things from Dec 23 and 24,** in the owner's own build only: it no longer runs only when you tap, and it hears what you say. It's behind its own switch, "Let Gemini help as I go", which is off until you turn it on. Private and medical things still never leave the phone, and "See what's sent" shows all of it.
- **Still true:** it comes out before testers get a build, and Apple's private cloud is the plan for everyone else. This is how we find out which of the three jobs is worth asking Apple's for.
- **It's working if,** over two weeks of real use: words get fixed more often than they get broken, and at least one in three steps gets added. Those numbers are ours, a guess to start from.

### Runway is the run-up to one big thing · Dec 26

- **Decided (the owner):** Runway gets you ready for one big thing: a trip, an interview, a wedding. Until now it spread every open to-do over the week.
- **Why:** it can be said in one line, and the name fits. "What does Runway do?" was still an open question for testers.
- **What it rests on:** the owner's call, and research on planning backward. People who planned from the finish back to today were more motivated, felt less time pressure and did better than people who planned forward. It helped with complicated goals and made no difference for simple ones (Park, Lu & Hedgcock, 2017, Psychological Science). One later thesis didn't find it for long-term goals.
- **Built the same day:** big things show under **Coming up** on Week. Each has its own page, with what's offered, your steps, and room to add your own. One gets a line on Today once it has started. Packing is a to-do with a list on it, and starts from your last trip's.
- **What Runway did before** is on To-dos as a plain button, "Find times for these". It helps in a busy week. It just isn't Runway.
- **One small thing isn't a runway.** A trip that only needs packing still has one tap, "Plan it". Two or more things get "Get ready", which opens the page.
- **Waits for the build after 36.**

### A quick list · Dec 26

- **The owner:** "You're leaving work and you got to run to the grocery store", or "somebody calls you and says, hey, we need this for the party… write these things down." They asked for this on Dec 22 too.
- **Decided (the owner):** "A quick one can be a list." So it's called a list, and it isn't a runway. Runway is for something coming, and finds the time. A list is for right now, with nothing to plan.
- **Built the same day:** say or type it in one go and it's one to-do with things on it, and "Add as 5 to-dos instead" is right there for when it isn't. "Keep on the Lock Screen" lets you tick things off without opening Runa. It goes when the list is done.
- **Changes Dec 23:** a to-do is still a name and one line, and now it can hold a list too.
- **The Lock Screen only when you ask,** one list at a time. It shows what you wrote on the list and nothing from your calendar.
- **What it rests on:** the owner's own life. Picking from things you can see is easier than remembering them (recognition over recall; Nielsen, 1994).
- **To check:** whether it beats Apple's Reminders for speed, which is the only reason to use ours.

### Runa looks for anything that means a trip · Dec 26

- **The owner:** "How are we gonna offer someone travel advice or preparation for travel if we don't even know that they're traveling?... We gotta check for bus ticket, like anything that people would do that would signify that they're going to be traveling."
- **What was wrong:** Runa found a trip mostly when the event said "flight", "train" or "bus". Of 15 made-up ways to write a flight, 6 came out right.
- **Now:** flights by airport code or airline, bus and train companies, hotels and Airbnbs, and long drives with a drive back. "MIA" is said as Miami. On 20 titles it had never seen, it found 14, with no false alarms on 30 lookalikes. Then the misses were fixed.
- **Careful with lookalikes:** "Delta interview", "AS 309" (a class) and "DEN - MIA" (a game) each need a second sign. A packing hint for a trip nobody's taking costs more trust than a missed one.
- **An old mistake found on the way:** there and back in one day, with both cities written, was taken for a change of planes, so Runa would have said to pack for home.
- **Still the owner's call:** tickets that are only in someone's email. Claude's pick is sending that one ticket to Runa from the share button, not reading the inbox.

### How Runa speaks first, and what it remembers · Dec 26

- **Decided (the owner):**
  - Speak first, in moderation: not "10 notifications a day", and nothing that has people "constantly checking the app."
  - Remember what's relevant, not "random things or everything."
  - Connect things in someone's week without seeming to know too much.
  - Say things clearly. "Thursday's packed. Like, what does that mean?"
  - The owner draws the pictures that know what day it is.
- **Proposed, in `Design/HowRunaThinks.md`:** hints ride inside the morning note and evening summary, a test for what's worth keeping, "connect things, never guess the story behind them", and the shape of a hint: what's coming, why it matters, what you could do.
- **Why:** three set times a day left people less stressed than notifications as they come, and none at all made them worry (Fitz et al., 2019). People follow new information when it hooks onto what they already know (Clark & Haviland, 1977).
- **Still the owner's call:** a trip from start to finish, with a list you can use again. (Runway: decided the same day, above.)

### The AI decides, inside guidelines we set · Dec 26

- **The owner:** "It needs to read it and make a decision based on the guidelines that we give on what to nudge or recommend. Otherwise, it's pointless." Not a chat, not "a one button click kind of thing", and "a little more alive."
- **Decided:** the owner sets the guidelines, not each answer. Runa speaks first. Every choice about it rests on research. No new build for this yet.
- **What it's for (the owner, same day):** "It's about AI making the app come alive. Like, that's the whole point of the AI." It should feel like it knows you. This is a few days of thinking, with no changes to the app.
- **Proposed, in `Design/HowRunaThinks.md`:** what a moment is, five steps, nine guidelines, where AI goes in Runa and where it doesn't, and how to test it.
- **Why the AI is checked by code:** about half of what two leading 2024 models offered without being asked wasn't wanted (Lu et al., 2024), and on our own voice lists the two together beat either one alone.
- **Partly settled the same day:** in the owner's own build, one switch lets Gemini look at the big things coming up without a tap each time (*Gemini helps where it takes understanding*). "What am I forgetting?" still only sends when you tap Ask. For everyone else it's still the owner's call.

### Being right comes first · Dec 26

- **The owner:** "The thing we need now is accuracy. We have to make sure that Runa is saying the right things at the right time to gain trust... it's really easy to claim your app can do something, but it's harder to build trust and actually accomplish those things."
- **What it changes:** what comes next is checking that what Runa already says is right, before it says anything new.
- **Why:** people drop a computer's advice faster than a person's after seeing it get something wrong, even when the computer does better overall (Dietvorst, Simmons & Massey, 2015).
- **How we'll know:** the test weeks in `Design/Instructions.md`, with the owner deciding what a good friend would say; the owner's two weeks with build 36; then the 6 in 10 question to testers.
- **Not settled: is a wrong hint worse than a missed one?** We've been saying yes, from alarms (Breznitz, 1984). A study of an email assistant found the opposite: people liked the version that caught more and was sometimes wrong, and the authors put it down to how easy those mistakes were to fix (Kocielnik, Amershi & Bennett, 2019). **Proposed, the owner hasn't decided:** the more Runa interrupts, the surer it has to be. A notification has to be nearly certain. A card you can skip can take a small chance.

### A heavy day says why · Dec 25

- **The owner:** "We should say why it was heavy."
- **Why:** a day with a real test or deadline counts as one step heavier than its hours, so 8 hours could say "steady" on one day and "heavy" on the next, with nothing to tell them apart. People trust a system about as much as it deserves when they can see its reasons (Lee & See, 2004), and "make clear why the system did what it did" is one of the 18 guidelines for human-AI interaction (Amershi et al., 2019).
- **Decided:** one word under "heavy" on Week: midterm, exam, final, quiz, test, presentation or deadline. "To-dos" when it's what you still have to fit in. "No breaks" when things run into each other.
- **Not when the hours say it.** "13h, heavy" needs no reason. A reason on every row would be one more thing to read.
- **One word, not the event's name.** The name is on the line right below.

### A meeting is never a deadline on the AI's word · Dec 24

- **What was wrong:** the phone's own AI read "Team standup" as a deadline. A day with a deadline counts as one step heavier, so three ordinary days said "heavy." Found while taking pictures for GitHub, not by a test.
- **Changed:** what a title *is* decides it. A meeting, a class, a call or a meal is somewhere you turn up, so the AI can't call it a deadline. "Stats class" is a class, and "Lab report" is still a report.
- **Same fix as "Gym"** (Dec 21), which the AI read as a private appointment. The AI may add what the rules missed. It may not overrule what a title plainly says.
- **Why it matters:** one wrong alarm costs more than one missed one. People stop listening to a warning that's often wrong (the "cry wolf" effect; Breznitz, 1984).
- **Answered the next day:** a day with a real test or deadline is one step heavier than its hours, and Week didn't say why. Now it does (see above).

### GitHub shows Runa as it is now · Dec 24

- **The owner:** "The only way people can see it is through my portfolio in GitHub." They asked for high quality pictures of what Runa does and its colours.
- **Decided:** real screens of the real app, never mock-ups, with a made-up week and nobody's real plans. All five themes, day and night. Two short films, because what Runa does happens when you tap.
- **Also changed:** the page opens with the owner's line from Dec 23, and claims that stopped being true are gone (that Runa adds a quarter to your to-dos, and the Mac app).

### What you read is on the left, what you tap is on the right · Dec 24

- **The owner:** "where it says groceries from yesterday and new date… it just looks off."
- **What was wrong:** "From yesterday" is a fact and "New date" is a button, and they sat side by side like one phrase. The button also started wherever the words before it ended, so no two rows lined up.
- **Changed:** the button goes to the right, next to the circle. On Week, where it says things like "Plan Wed, 6:30 PM", it's always on the line under the name.
- **Why:** things that are close together, or in one line, read as belonging together (proximity and alignment, from the Gestalt principles; Wertheimer, 1923). Now the words make one column and the buttons make another. It's also where a right thumb reaches (Hoober, 2013).
- **What to watch:** the button is closer to the circle that finishes the to-do. There are 16 points between the two touch areas, and Undo comes up after a tick.

### The menu's line rises over the mic · Dec 24

- **The owner:** "maybe like a little hump… right now it's just a straight line. It looks a little weird."
- **What was wrong:** Today and Week are places you go. The mic does something. Three things in a row on a flat line said they were the same kind of thing. Apple says to use this bar to get around, not for actions ([Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)), and Runa breaks that on purpose, because adding a to-do is what you do most.
- **Changed:** the line curves up over the mic, the way the horizon does in Runa's pictures and the arc does in its icon. While you're talking to Runa it settles flat.
- **What it costs:** 14 points of the page, in the middle only. The sides are as low as they were ("it kind of tightens the screen", Dec 23).
- **Rests on:** the owner's eye, and Apple's rule. Nobody else has seen it yet.

### The phone's own AI sorts what you say · Dec 24

- **The owner:** "I don't see how we're gonna be able to do the voice section without an AI. It's pretty bad." Tested, and they were right: Runa's rules got 8 of 30 made-up lists.
- **Decided:** Apple's AI, the one that runs on the phone, reads what you said. Code checks the answer and takes out anything you didn't say. It's free, it works offline, and nothing leaves the phone, so there's nothing to ask permission for.
- **How good:** 25 of 30 on lists it had never seen. 27 of 35 when the Mac's voice read them out loud (`Design/Instructions.md`, "Voice").
- **What else was on the table:** Gemini. It would send what you say to Google, and this job doesn't need it.
- **The check comes first.** People stop checking an automated helper that's usually right (Parasuraman & Manzey, 2010). So Runa never adds the list by itself: you see it, fix a name with a tap, and add it.
- **Phones without Apple Intelligence** get the rules, which are better too: 7 of 10 on the last new lists.
- **What would change our mind:** the owner's own voice on a real phone. If the words come out wrong, the hearing is the problem, and a better reader won't help.

### A tap on a to-do's name opens it · Dec 24

- **What was wrong:** a to-do with no date has "Plan Mon, 8:30 PM" right under its name, and that button's touch area reached up over the name. Tapping the name put it on the calendar and never opened it. Found by a script that taps, and proved with a test that taps the name in three places.
- **Changed:** the name has its own touch area, in front of the button's, and the button's extra room goes down and to the right, never up. Moving the button's room alone wasn't enough: iOS adds some of its own.
- **Why:** when two things you can press sit close together, the space between them belongs to the one that does less. Opening a page is easy to back out of. Something landing on your calendar that you didn't ask for isn't "helpful."

### Helpful, smarter, easier · Dec 24

- **Decided (the owner):** those are the three words. "We want to make people's lives easier and be helpful at the same time while not being a hindrance." A phone is "an extension of us," and Runa should make that extension "helpful and smarter versus being a distraction or taking up time."
- **How it's used:** every feature, line and notification has to be at least one of the three, and never in the way. If it isn't, it's cut or parked.
- **Never:** an app that "constantly spams or is in the way or is annoying."
- **Why it's defensible:** people already use the world around them to remember for them, from a note on the door to a phone. It has a name, cognitive offloading (Risko & Gilbert, 2016). The catch: they do it when they *believe* it helps, and that belief isn't always right. So Runa has to earn it by being right, and be quiet when it has nothing.
- **What would change our mind:** testers who turn the notifications off, or who say Runa was one more thing to check.

### Looks are never for sale · Dec 24

- **Decided (the owner):** no charging for themes, colours or app icons. "That's just kind of lame." A special theme sold after launch was considered, and the answer was the same.
- **Decided (the owner):** make it helpful first. "If people want to pay for it later on, they can." No target for how many.
- **Still open:** what is in Pro, and whether it's the AI. The owner: "we don't know how the app is going to function without an AI component to it."
- **What we know about that:** without any AI, Runa still reads the calendar, sorts out a spoken list, finds times, builds a runway, and brings up packing, presents and interviews from its own rules. What only an AI adds is everything those rules don't know, like a cake, a passport or a table for six.
- **Proposed (Claude):** the basic app is whatever works with no AI. "Runa noticed" is what might be worth paying for later, with some of it free so people can see it work. Nothing gets locked until testers tell us what they'd miss.
- **What would change our mind:** the owner's two weeks with the AI. If it finds nothing the rules didn't, there's nothing there to sell.

### "What am I forgetting?" is the selling point · Dec 24

- **Decided (the owner):** "We should aim for what am I forgetting with Runa. I think that could be the selling point." And Runa has to be "worth paying for."
- **Why it's defensible:** remembering to do something later has a name, prospective memory. Don't say it's the kind of forgetting people do most: diary studies disagree. A 2023 one, with adults aged 25 to 91, found that failing to recall something was more common. Plenty of apps hold a list. We've found one, Composed, that comes close to looking for what isn't on it.
- **What it rests on so far:** the owner's own weeks. Nobody else has been told something by Runa that they'd truly forgotten. The Gemini trial and the 6-in-10 question are how we find out.
- **What follows:** the AI's instructions get their own page and a log, `Design/Instructions.md`, and a change goes in only if it does better on the same weeks. What gets people to pay is in `Design/Positioning.md`.

### A to-do's page stays open while you change it · Dec 23

- **What went wrong:** each row showed its own page. A new day moved the row to another part of the list, and the page shut with it, before you could pick a time. It's likely part of the owner's "I'm trying to change the date… it doesn't change in the app."
- **Now:** one page, opened from one place, whichever row you tapped. It closes when you say so.
- **Why:** you decide when you're finished, not the app (user control; Nielsen, 1994).

### Walk through every flow before a build · Dec 23

- **Decided:** `Testing/Walk/TapTests/WalkTests.swift` taps through Runa the way a person would, and a build waits until it passes. What it covers is in Testing/Plan.md.
- **Why:** the tests checked Runa's rules, and nothing checked the screens. The first walks found seven things the tests couldn't: a to-do's page shutting when its day changed, Runway saying "No room" with days open, a second Undo over the first, work hours missing from Week, To-dos opening half way down, Week not going back to the top when tapped again, and the add box closing before the keyboard came.
- **What it can't tell us:** how anything feels, and whether a new person understands it. That takes people (task-based usability testing; Nielsen & Landauer, 1993, on why about five is a good first round).

### You can see the hours Runa leaves alone · Dec 23

- **What went wrong:** the older looks shaded your work hours on Week. The five new themes left them out, so a day with work and a full evening looked open while Runway said "No room". Found by walking through the app: even knowing the code, it read as a mistake.
- **Now:** a pale band on the day's line, and "Work, 8:30 AM–5:30 PM" under Free time on the day's page.
- **Why:** show what the system knows (visibility of system status; Nielsen, 1994), and people only trust automation when they can see its reasons (Lee & See, 2004). It may also be behind the owner's "why is it saying I don't have enough free time today?"

### What's left from before can go on any day · Dec 23

- **What it did:** once a to-do's day had gone by, Runa only looked for time today. With a few of them today filled up, and it said "No room" and "Not enough free time today for what's left from before" with the whole week open. Found by looking at Runway on the test phone.
- **Now:** today first, up to three, then the days after. It doesn't say there isn't enough time for something that has no day any more.
- **Why:** the owner's rule from build 32, that "not enough free time" is said only when it's true. A late to-do is the one most in need of a new time.
- **Would change our mind:** people who'd rather be asked for a new day first.

### No build goes out with something we know is broken · Dec 23

- **The owner:** "Let's stop rushing builds when we know things are broken."
- **What happened:** build 33 was ready to upload while Runway was known to be unfinished, and the walk through every screen had never been completed.
- **The rule:** a build goes out when everything on the "Before the next build" list in `Testing/Plan.md` is fixed or checked. What only a real phone can show is listed there too, so it's known and not a surprise.
- **Why:** each build costs the people testing it some patience, and a first try only happens once.
- **Would change our mind:** something that can only be found out by using it. That's a reason to send a build, with the question written down first.

### You can see your runway after you add it · Dec 23

- **The owner:** "when we get done with it, where is it going?"
- **What it did:** one sentence, gone after eight seconds, with Undo.
- **Now:** the same list stays, with solid marks where the draft's were dashed, until you tap Done. Tap one to open its day. Afterwards one line on Week, "4 to-dos have a time this week", opens it again.
- **One source of truth:** it's read from your calendar each time, not kept as a list of its own, so moving or finishing something shows there too.
- **Also wrong, and fixed:** it said "All 0 have a time now" if every time had gone, and "give it a time below" where there was nothing below. Undo now goes away once you've moved or finished something, because it would have taken that back too.
- **Why:** people should always be able to see what the system just did (visibility of system status; Nielsen, 1994).
- **Would change our mind:** people who tap Done straight away every time. Then a sentence was enough.

### What Runa is, settled · Dec 23

- **The owner:** "I think we have a good product direction... It's supposed to help you not forget things. It's supposed to make your phone smarter."
- **In one line:** Runa helps you remember what you'd forget, and finds time to do it.
- **What it replaces:** the November idea of a Mac app that estimates your load. Load still matters, because it's how Runa finds a time that fits. It isn't what Runa is for.
- **How to use it:** a new idea has to help someone remember something or find time for it. If it does neither, it's parked.
- **Would change our mind:** testers who love it for something else.

### Gemini, as a trial in the owner's own build · Dec 23

- **The owner:** "since we're going to be using an AI anyway... does it make sense to plug in like a Gemini API or something now, just on this build, like this internal build", then "Okay we will use Gemini."
- **What it's for:** finding out whether a bigger model notices what Runa's rules can't, before Apple answers about its private cloud. Apple's is still the plan for everyone else. This one is only for the owner.
- **What it does:** one question, "What am I forgetting?", asked only when you tap. It picks up to three things to do and says which event each is for. Runa checks them, works out the day itself, and writes the words around them. You add one or skip it.
- **What the rules check:** the event has to be on your calendar, the thing can't already be on your list in other words, nothing medical, no links, and the day can't be past or after the event. An idea that fails is dropped without a word.
- **What's sent:** the next two weeks of event names, days and times, and the names and days of your open to-dos. Links, email addresses and long numbers are taken out first. Private events, medicine, events you've hidden, calendars you've turned off and Apple's Reminders are never sent. You see all of it, word for word, before the first time it goes.
- **Whose key:** the owner's, with billing on. It stays in the phone's Keychain, on that phone only. On a paid key Google says it doesn't use what's sent to improve its products and keeps it up to 55 days to check for misuse. On a free key it can use it, so Settings says so.
- **Who can see it:** nobody by accident. It's hidden until the version in Settings is tapped five times, and does nothing without a key. It comes out altogether before testers get a build (`OutsideTrial.isIncluded`).
- **A small model on purpose** (Gemini 3.5 Flash-Lite). If a small one is good enough, Apple's may be too. If only a big one is, that's worth knowing before we promise anything.
- **Why it names where it looked:** when it finds nothing it says "Nothing else in the next two weeks of your calendar," not "you're all set". People take a helper's silence as "you're fine" (Parasuraman & Manzey, 2010).
- **It's working if:** over two weeks of the owner's real use, at least one in three ideas gets added, and one or more is something they'd truly forgotten. Those numbers are ours, a guess to start from.
- **Would change our mind:** ideas that are obvious, wrong or about things already handled. Then the model isn't the missing piece, and Runa's own rules are where to work.

### Things go where people already look · Dec 23

- **The owner:** "I love to make things that feel easy to use, like where everything is in places where it should be... I don't want to reinvent the wheel. We should just make it very intuitive and very easy to use. That's the whole point of the app."
- **The rule:** use the way iPhone apps already do it, unless Runa has a reason not to. The menu is at the bottom, Back is at the top left, a tap opens something, and a change happens when you make it. Runa can look and sound like itself. How it works shouldn't need learning.
- **Why:** people spend most of their time in other apps, so they arrive already knowing how apps work and expect yours to be the same (Jakob Nielsen's rule of thumb, known as Jakob's law; it's from his experience, not one study).
- **The test for a new screen:** can someone who has never seen it do the main thing without being told how?
- **Would change our mind:** watching testers get it faster some other way.

### One place for a to-do's day and time · Dec 23

- **What set it off:** the owner gave an old to-do a new time and the app didn't change: "it is saving, but like it's not changing in the app." Then: "It feels like we have a bunch of different modules that are just plugged into different brains... We need the app to have like a nucleus, a singular source of truth."
- **What we found:** the day, the time and the calendar were changed in three separate places. Runa also only looked for its own times seven days ahead, so one set for ten days out was on the calendar and nowhere in the app.
- **What changed:** every change goes through one place. A time later than its day moves the day. A new day moves the time, or takes it off if nothing is free. One Undo puts both back. Runa knows its own times up to a year ahead.
- **A to-do's page has no Save.** Each tap happens at once. The day used to wait for Save while the time didn't, so a new day got lost if you went on to pick a time.
- **How we know:** a check changes one to-do eleven ways (`-RunaAsk dates`) and after each one asks Today, Week, the calendar, the top card and Worth knowing. If any of them disagree, the build isn't ready.
- **Why:** if two screens say different things, people stop believing both (consistency; Nielsen, 1994).

### Runa doesn't guess how long things take · Dec 23

- **The owner:** "we just need to stop trying to predict how long something's gonna take... I don't know if we can do that without having an AI."
- **What it broke:** three to-dos were each guessed at half a day, so Runa said there wasn't enough time on a day with seven free hours.
- **What changed:** "How big" is gone. Runa sets aside an hour unless you say a length ("essay fri 2h") or pick your own times.
- **"Not enough free time" has to be true.** It counts the length you said, or half an hour each, the shortest time Runa sets aside. The day itself counts, since "by tomorrow" can be done tomorrow. What already has a time doesn't count again.
- **The trade-off:** an hour is wrong for plenty of things. But it's plain to see and easy to change, and it doesn't pretend to know you.
- **Rests on:** the owner's own use. People guess badly how long their own work takes (Buehler, Griffin & Ross, 1994), and Runa was guessing with less to go on.
- **Would change our mind:** an AI, or your own history, that guesses well enough to be worth showing.

### A to-do is a name and one line · Dec 23

- **The owner:** "the information is very scattered." A row had up to four lines, in different sizes and colours.
- **What changed:** the name, then one line: when it's for, and the one thing to do about it ("From 16 Dec  New date"). Facts are quiet. Only what you can tap has the theme's colour.
- **What it gives up:** at the largest text sizes the line breaks in two, so nothing is cut off.

### One set of gaps, two left edges · Dec 23

- **The owner:** "the biggest issue with this app is spacing."
- **What we found:** the app had a set of sizes for gaps and dozens of places that ignored it by a point or two. Titles, cards and words each started in a slightly different place.
- **What changed:** a page has two left edges, one where cards start and one where words start. Every gap comes from the same short list, and gaps inside a group are smaller than gaps between groups. A test fails if a new screen uses any other number.
- **Why:** things close together read as belonging together (proximity, one of the Gestalt principles; Wertheimer, 1923).
- **More room:** the bottom menu is 24 points shorter and the top of Today is smaller, with the same look ("it kind of tightens the screen").

### A day's fill you can see, and a sun that moves · Dec 23

- **The day strip:** "you can barely see that gray." It now fills in the theme's own ink, at the lightest strength that still stands out from the page (3 to 1, the accessibility guideline for graphics; WCAG 2.1). It counts things to do as well as events.
- **The voice picture:** "the reflection onto the water with the sun looks a little cheap." It's gone. The sun's rays turn slowly while Runa listens. With Reduce Motion they stay still.
- **When it stops listening:** "it stops really, really fast." It waited for words to stop arriving, and words arrive late. Now it waits for four and a half seconds of real quiet, or nine before your first word. It also carries on when the microphone changes, like when headphones connect, which used to end it.
- **Not known yet:** the times are our guess. Only a real phone in a real room can check them.

### Every tap shows it registered · Dec 23

- **What set it off:** a line the owner passed on as good feedback: tiny interactions mean "consistent spacing, clear feedback, and states that don't leave you wondering whether a tap registered."
- **What we found:** it was uneven. On the iPhone, 31 places in the code had buttons that gave a little under your finger. 47 only dimmed slightly, and one of them was the circle that ticks off a to-do.
- **What changed:** those 47 now give the same way. The Mac panel is left for later. With Reduce Motion it dims and doesn't move.
- **Why:** people need to see that something happened, right away (visibility of system status; Nielsen, 1994). A tap with no answer gets tapped again.
- **The rule from here:** before adding a new interaction, check that the plain ones all answer. Special touches come second.

### Apple's private cloud AI is enough for now · Dec 23

*Still the plan for everyone. Gemini is being tried in the owner's own build in the meantime (above).*

- **The owner:** Apple's private cloud AI "will be good for now... if we design the app the right way, we will only need to use the cloud AI." Gemini or Claude only if Runa needs something stronger later.
- **What that asks of the design:** Runa's own rules do the planning, and the AI only gets small jobs with a clear answer. A job that needs a bigger model is a sign to rethink the job first.
- **What doesn't change:** off until you turn it on, Runa says what it sends, and private events and medicine are never sent (Dec 22).
- **Waiting on:** Apple. We applied to the Small Business Program on Dec 22, and the request for the private cloud comes after that.
- **Would change our mind:** testers wanting something the small jobs can't do, shown with real examples.

### Runa looks like an almanac · Dec 23

- **The owner:** Runa's look "kind of reminds me of Headspace". They wanted something "a little bit more serious", not more techie, with a vibe of its own. Shown the same screen four ways, they picked the almanac: "Almanac is clean."
- **What it is:** a sturdy book font for what Runa says, thin engraved pictures, ruled lines and smaller corners. Buttons, times and to-do names stay in Inter, which is easier to scan.
- **Why it fits:** an almanac is the yearly book people opened to see what was coming and when to do things. That's Runa's job.
- **What the mock-up showed:** changing only the font still felt like the old look. The round sun, soft hills and pill buttons did most of it, so the pictures change too.
- **One ink, and a second for what's soon.** Old calendars printed the days that mattered in red (a "red-letter day"). It's the rule we already had: gold means soon (Dec 22).
- **What it isn't:** Sunflower also uses a book font. Theirs is thin and delicate. Ours is a Clarendon, the thick kind made for posters and timetables. No fake paper, stains or handwriting.
- **Rests on:** the owner's eye. Small font studies find little difference in how easily people read letters with and without serifs (Arditi & Cho, 2005; six people, two of them with low vision), so this is about feel and not about reading better.
- **Would change our mind:** testers calling it old-fashioned or hard to read, or it failing at the largest text sizes.
- **Seen on all five themes and the busier screens, the owner:** "exactly what I was looking for... really creative and nice, and yeah, it just looks unique."
- **Built Dec 23:** Today, Week, adding by voice or typing, a to-do's page, Settings and the theme list. **Still in the old style:** the app icon, the widget and setup's example.

### Five themes, named after what an almanac tracks · Dec 23

- **The names:** Dusk is **Nightfall**, Tide is **High Tide**, Grove is **Seedtime**, Ember is **Harvest**, Midnight is **New Moon**. The owner likes them. Sunflower already uses Dusk and Ember.
- **Nobody loses their theme.** The names are only labels; what's saved is the same.
- **Colours:** one ink on tinted paper by day, and the same picture in light lines on near-black at night. All five pass the contrast tests on page and card, day and night.
- **Daytime gold is burnt orange in words and real gold in shapes.** Gold dark enough to read on a light page goes brown, and the owner has never liked the brown.
- **Not sure about:** "Seedtime". People may not know the word. Ask testers; "Planting" is the plain choice.
- **Couldn't check:** the theme names other planners use. They aren't listed anywhere we could find.

### The second colour lands · Dec 23

- **The owner:** "the biggest thing now is just making sure that it has the right kind of interactions." So the first of Runa's own moves up from after the test.
- **What happens:** tap Today or Week and the colour in its icon arrives slightly off, then settles into place, in about a third of a second.
- **Why this one:** old printing put down one ink at a time, and the second had to land exactly on the first. It belongs to this look and nobody else's. It takes the place of the earlier idea (a rising sun and filling dots), because one movement can work for every icon.
- **What it tells you:** which page you're on, right where you tapped. With Reduce Motion nothing moves and the colour still changes.
- **The picture on Today has a job too:** the sun or moon climbs as the next thing gets close, and New Moon's moon fills. While you talk, the rays, waves or wheat follow your voice.
- **Rests on:** the owner's eye and a guess of ours. Watch whether testers notice it, and whether anyone finds it fussy.

### Someone who writes for a living helps with the words · Dec 23

- **The owner** is getting help with the writing from a marketer they know, and asked for a place to fill things in.
- **What changed:** the page with the 30 most-seen lines has a second column for them, a short brief on what Runa is and what not to promise, and a new part for the words people see before they download it (App Store line, first screenshot, asking someone to test).
- **One person picks the final line:** the owner. Two people writing is good for ideas and bad for a voice, unless one of them decides.
- **The line to hold:** words that sell go outside the app. Inside, a line stays only if it helps someone decide, get unstuck, or know what happens to their data (Dec 22).

### Runa stops asking how hard things are · Dec 23

- **The owner:** "It just feels kind of like performative. Like, are we really measuring properly based on that? I don't know if it's worth using until we know the person better." And: "Let's just make the app work."
- **What it was:** every to-do needed easy, medium or hard before it would save, and events could be marked too. Runa counted a hard hour as 1.3 hours and an easy one as 0.7. Those numbers were ours, not from a study.
- **Gone:** the question when you type, say or edit a to-do, the button on events, "How hard is…?" in Worth knowing, the Mac's evening rating, and the bars beside a to-do. Answers already given aren't used. A to-do is added in one step now: type it, press return.
- **What Runa goes by instead:** time. How long something is, when it's needed by, and how much free time there is before that. "Heavy" still appears on a full day, and it only means full.
- **Why:** one word picked before you start isn't a measurement. It also sat between someone and getting a thought out of their head, which is the moment Runa is for.
- **What we lose:** Runway used to put hard work on lighter days, and not two hard things on one day if there was another choice. Now it goes by size, date and how full each day is.
- **For later, with Apple's private cloud AI:** a better sense of what a day takes for this person. Three things to hold it to: it learns from what happened (what got done, what got moved) and not from guesses about the person; the person can see it, fix it and delete it; and it lives on their phone, because Apple says its private cloud keeps nothing after it answers. Until then this changes nothing about the Dec 15 rule: Runa doesn't guess how hard your life is.
- **Rests on:** the owner's own use, and the made-up numbers underneath. We looked for a study on how much a question at the moment of adding costs people and couldn't open the one we wanted to check, so we don't claim one.
- **What would change our mind:** testers saying Runway keeps stacking draining things on one day.

### Less to read, and three things gone from Week · Dec 22

- **The owner:** "Sometimes there's areas on the app where there's text that doesn't need to exist, or instructions that don't need to exist, or explanations. It just overcomplicates the app." The scorecard "is pointless", and the hour-by-hour page "just doesn't work."
- **Gone from Week:** the block about the on-device model, the scorecard with its "0/14 rated" ring, and the page where you dragged to-dos hour by hour. A day opens the same simple page as from Today: its free times, and what's on.
- **The evening question went from the iPhone too** ("How heavy did today feel?", which only showed in Full). All it did that you could see was fill that ring.
- **The test for every line of text:** does it help someone decide something, get unstuck, or know what happens to their data? If not, it goes. How Runa works, how to use a gesture, "you can change this later", and lines that said the title again all went. So did the advice in Worth knowing ("Even 10 minutes between meetings helps") and the "how hard?" button on every event in a day.
- **What stayed:** the privacy promises, what to do when a permission is off, words that explain a choice you're making, and what's read out by VoiceOver.
- **Why it's right, from research:** people don't read manuals. They start using the thing, because they came to get something done (Carroll & Rosson, 1987, "the paradox of the active user"). And needless words compete with the ones that matter (Nielsen's heuristic on minimalist design). The same guidance warns that a page can look clean and still fail if it leaves out what people need, which is why the test above has a "get unstuck" in it.
- **What we lose:** the scorecard was also how someone could check Runa's record. The ✦ mark still says what the on-device model did and lets you fix it, where it happened.
- **Kept underneath:** Runway still learns which part of the day your planned work gets done in. It just doesn't report on it. The hour grid's rules are still in the code, tested, if we find a better page for them.
- **Rests on:** the owner's own use for all three; the research above for the text.
- **What would change our mind:** testers stuck on a screen where we cut a line. Then the screen is unclear, and we fix that before putting the line back.

### The day graphic comes off the iPhone · Dec 22

- **The owner, using it:** "It gets stuck specifically on the graphic, the line, the circle, or the arc... and you can't move the app." Then: "It's pretty", but "is there even a point of having it?" and "your thumb literally blocks the text."
- **Decided:** it's gone from the iPhone, with its switch in Settings and its step in setup. The Mac and the widget keep it. Setup's example day still draws one, as a picture you don't touch.
- **It broke scrolling:** in the simulator, all four swipes that began on the arc went nowhere. The same four on the list above it all moved the page. We'd put a short hold in front of the slide so it wouldn't get in the way of scrolling (Dec 17), and it did anyway. Other developers have reported gestures like it blocking scrolling since iOS 18 (Apple's developer forums, thread 760035).
- **It hid its own answer:** you slid a finger along it to read it, and the finger covered it. That's a known problem with touch screens, called occlusion. One fix is to show a copy of what's under the finger, off to the side (Vogel & Baudisch, 2007).
- **It said things twice:** the row of dates shows how full each day is, the list shows what's on and when, and the block at the top says what's next. Its one extra was the open time left, as a number.
- **Rests on:** the owner's own use, the swipe test, and that study for the finger. That the rest of the page covers it is our judgment.
- **What would change our mind:** people in the test asking how much of their day is left. Then it's a line of words, or a picture you only look at.
- **The rule we take from it:** if you have to touch something to read it, your finger can't be on top of the answer. And nothing on a page that scrolls gets to hold on to your touch.

### Runa makes your phone smarter: it can use Apple's Reminders · Dec 22

- **The idea (the owner):** "having Runa just make your phone smarter is good." Apple's Reminders is already there, so use it "to pull information and offer nudges." And: "our phones are an extension of us... how do we make that augmentation more valuable to the person that's using it in a non-intrusive way, where they just feel like their phone has just gotten smarter?"
- **Decided:** Runa can read Reminders, and only when the person turns it on ("we need the person to turn on the reminders"). It's the third source, after the calendar and email.
- **What it does:** today's reminders sit under your to-dos, marked as from Reminders. Tick one off in either place and it's done in both. "What am I forgetting?" looks there too. And Groceries says how your grocery list is doing: when it's empty you see it before you go, and can fill it in one go.
- **Why there and not as a notification:** a reminder works best at the moment it's for (McDaniel & Einstein, 2000). The line sits on the groceries themselves.
- **The research behind it:** philosophers have argued a notebook you always carry works as part of your memory (Clark & Chalmers, 1998). Letting something outside your head do some of the work is called cognitive offloading; it has large benefits, and possible costs (Risko & Gilbert, 2016). And in a lab study, a demanding second task made people forget what they'd meant to do, unless the reminder was easy to notice; then the difference went away (Harrison et al., 2014).
- **Runa sits on top.** It never asks you to move your lists in. That's the answer to "why not just use Reminders?"
- **What not to claim:** that Runa makes *you* smarter. The research says you forget less, not that you think better. "Your phone gets smarter, so you forget less" is one we can defend.
- **Choices I made:** a shopping list never fills up Today, since only reminders with a day show. Ones that went by stay for two weeks. A repeating one can be ticked off but not undone, because Reminders has already moved on to the next.
- **The promise in setup changed with it:** "no other apps" became "no watching other apps", since Reminders is one, and a promise has to stay true.
- **If Apple builds it (the owner):** "maybe this app will be meaningless at that point, but I still want to try."

### Runa has to feel like its own · Dec 22

- **The owner:** "I don't want it to feel like somebody else's app... taste is a big part of why people download apps." Good function is "the basic core thing. Every app has to have" it. How it looks and feels is what gets people to come back and share it.
- **What the research says:** close to that. In a study of good experiences with technology, meeting a need went with how a product feels (interesting, one's own) far more than with how easy it is to use. The authors call ease of use a "hygiene factor": missing, it annoys you; present, it isn't what you love (Hassenzahl, Diefenbach & Göritz, 2010).
- **What it doesn't say:** nothing here is about Gen Z. Ask testers instead of assuming.
- **What it means for the order:** function first ("Let's focus on functionality"), then the micro interactions. The owner leads the creative side; Claude builds it and keeps it fast.

### Worth opening, not worth hanging out in · Dec 22

- **The owner:** "I don't necessarily want people to hang out in Runa, but I want people to feel like they can get a lot out of using it." They named Pinterest: hard to put down, calming, good for sorting ideas, "but a lot of it is just kind of like you're just kind of wasting your time." So: "how do you capture enough attention for something to be valuable, but also not waste people's time?"
- **What the research says:** it's less about minutes and more about whether you meant to. In a study that followed 45 people's phones for two weeks, habitual use felt less meaningful than use with a purpose, and left people feeling less in control. Getting things done, looking something up and talking to someone felt the most meaningful. A short escape could be worth it too (Lukoff et al., 2018).
- **Even Pinterest says so:** with UC Berkeley and the Integrity Institute, it published a guide on asking people what they think instead of only counting what they tap.
- **Proposed rule:** short visits, and you leave lighter than you came. The fun goes into the moments that already happen (adding, finishing, Runway landing), never into reasons to stay.
- **So Runa won't have:** streaks, a feed to scroll, red badges, or a notification whose only job is to bring you back.
- **How we'd know:** ask, don't count minutes. The survey already asks for one time it helped, and how they'd feel without it.

### Connecting your calendar never dead-ends · Dec 22

- **What went wrong:** the owner deleted Runa and set it up again. "The calendar wasn't popping up, and then all of my stuff randomly showed up."
- **Decided:** your day appears once, when it's ready. The button says it's working. If the iPhone doesn't ask, there's a way to Settings. Anything iCloud brings back says so.
- **Why:** people should always be able to see what the system is doing (Nielsen's first heuristic), and this is the first thing a tester does.

### Runa is free, with a paid Pro · Dec 22

- **Decided (the owner):** "We are definitely going freemium." What's in Pro, the price and the date are still open.
- **Proposed line between them** (reopened Dec 24, see "Looks are never for sale")**:** free Runa makes sure nothing gets forgotten. Pro plans the whole week for you. So to-dos, voice, nudges, reminders and "What am I forgetting?" stay free, and Runway is the first candidate for Pro.
- **No ads, ever (the owner):** "I'll never serve ads no matter the price or offer."
- **Proposed, never for sale:** privacy, undo, accessibility, and a reminder about something that matters.
- **During the test:** everything is unlocked and there's no upgrade page. Testers are told some of it may be paid later, so nobody feels tricked.
- **What it rests on:** the owner's call, plus two apps. Structured is free with no ads and sells Pro. Sunflower has four things in both plans and four only in Pro, at $9.99 a month. Its icons and skies weren't locked on the free plan (seen in the owner's recording).
- **What to expect:** about 2 in 100 downloads pay within 35 days in a typical freemium app (RevenueCat, 2026). A hundred testers can't tell us about price. They can tell us what they'd miss.
- **What would change our mind:** testers who love Runa and never touch Runway. Then the line is in the wrong place.

### Runa's words are written by a person · Dec 22

- **What:** the owner writes the 30 lines people see most: the welcome, the nudges, the ways out, the empty screens, the short confirmations. They're in Notion, on "Runa | The 30 lines I write myself". Claude works out the habits in them and brings the rest in line, and the owner checks those.
- **Why:** Sunflower "felt like somebody wrote every single line", and Runa's writing shouldn't feel like AI. "Even if I have to write it all myself… I don't mind doing that."
- **Why not all of them:** by a rough count there are about 450, and most are labels. What makes writing feel written is one person's choices, kept up everywhere.
- **Still open:** whether Runa ever says "I", whether it's ever funny, and what it would never say. The owner answers those after writing.
- **What would change our mind:** testers still say a line sounds like a robot wrote it.

### No new features until people have tried it · Dec 22

- **Decided:** finish what's started, then a TestFlight test with about 100 people. New ideas are parked, not built.
- **Why:** the owner: "It doesn't need to be perfect right now. We can build and add stuff later. I think we have enough now."
- **How (proposed):** 10 to 15 people for a week, then the rest. If something is broken, a hundred people would all meet it on their first day, and a first try only happens once.

### Our own use is part of the research · Dec 22

- **Decided:** what comes up while using Runa day to day counts as evidence, and gets written down as it happens.
- **Why it's defensible:** designing something you truly need, and using it for a long time yourself, is a known method in HCI: autobiographical design (Neustaedter & Sengers, 2012). It shows you details a short test never would.
- **Its limit:** one person. It says what to build first, not whether it works for others. The testers are for that.

### Runa notices the small things · Dec 22

- **Decided:** this is Runa's personality. The owner: "I'm very detail oriented emotionally… I want it to feel like it pays attention to those little tiny details that some people might not pay attention to."
- **Rests on:** the owner's own way of looking at people. It's a choice about character, not a finding.
- **What it means when building:** before a screen or a sentence is done, ask how it lands on someone having a bad day.
- **Already like this:** a private appointment is never named. "I'm good" covers "already did it" and "not doing it", so nobody has to explain. Groceries aren't offered when shops are closed. An interview is always said with its day and time.
- **The line not to cross:** noticing helps until it feels like being watched. Runa only uses what's on your calendar and your list, and can always say why it brought something up.

### A bad day gets options, not a no · Dec 22

- **Decided:** **Not now** opens a short list: just 30 minutes, another time, ask me tomorrow, order the groceries instead, or drop it. A reminder has **Just 30 min** and **Another day**.
- **Why:** the owner: "What do we do when somebody can't study for an hour? What do we do when somebody can't get groceries on Tuesday?" They also found Runa "a little bit abrupt… maybe I can't do that right now".
- **Rests on:** the owner's own life, and studies of heart patients trying to keep exercising. Deciding ahead what you'll do when something gets in the way helped, on top of deciding when and where (Sniehotta and others, 2005, 2006). Exercise after heart trouble isn't groceries, so that's a step we're taking.
- **Our guess:** half an hour is enough to start on something.
- **Would change our mind:** people always picking the same one. Then it should be a button, not a menu.

### Runway plans a real week · Dec 22

- **Decided:** a big to-do gets several shorter sittings on different days. Getting ready for an interview, packing and gifts are in the plan too. A day at work counts as load, and its evening isn't filled past about two and a half hours.
- **Why:** a realistic full week has a job, six assignments, two interviews, groceries, a postcard and a trip in it. The old Runway gave the research paper two of its five hours and forgot both interviews. That week is now one of the automatic tests.
- **Rests on:** spreading study over days helps people remember it (Cepeda and others, 2006, a review of 317 experiments). That's strongest for facts and words. For a paper or a problem set it's mainly a way to make things fit.
- **How it looks:** the plan lands on your week one piece at a time, in under a second. The owner: "you just do it, and it goes quick."
- **Our guesses:** two hours a sitting, two and a half hours an evening, a work day counting for a quarter of its length.
- **Not decided:** the name. The owner isn't in love with it. Ask testers what they think "Runway" does before they tap it.

### Runa doesn't say how long something will take you · Dec 22

- **Decided:** "2h to start with", never "this takes 5 hours".
- **Why:** the owner: "We don't really know how long it's going to take somebody." People guess their own work too short, mostly because they don't think about how long the last one took (Buehler, Griffin & Ross, 1994). So the best source is your own past, not an AI's idea of an average person.
- **Where it goes next (not built):** learn from how long your own to-dos took, on the phone, and show what it learned.

### A party with presents brings up the present · Dec 22

- **Decided:** a white elephant, Secret Santa, baby or wedding shower, or housewarming on your calendar brings up a gift, with the budget if the title has one ("Around $20").
- **Why:** the owner's example. It replaces the idea of asking about Christmas: what's on your calendar says what you celebrate, so Runa doesn't have to.

### Apple's private cloud AI, as soon as Apple says yes · Dec 22

- **Decided:** once the Small Business Program accepts Runa, use it. The owner: "I'm not going to limit myself to just local AI." Privacy stays the headline: "I just want everything to be safe."
- **Why Apple's and not another:** no cost per use, and Apple says requests are never stored. Others keep them for a while, even when they don't train on them.
- **Still true:** off until you turn it on, and Runa says what's sent. It needs a newer phone and iOS 27 and has a daily limit, so Runa has to be good without it.
- **Not doing:** a test version with a different company's AI. It would be work to throw away.

### Runa is about unfinished things, and it nudges · Dec 22

- **Decided:** the target is unfinished things. Runa brings them up as a light question you can wave off: "Maya's birthday is on Sunday. Got a gift yet?" No orders, and no "pack for 1h 30m".
- **Why:** the owner: "Unfinished things. That is it… I want it to be like a nudge, like to feel like, oh wait, I do have to do this… a fun nudge to push you to potentially make your life easier."
- **What the research adds:** people tend to go back to something unfinished on their own (Ghibellini & Meier, 2025, a review of the interruption studies). So a reminder can be light: the pull is already there. The same review did *not* find that people remember unfinished things better, which is the popular claim (the "Zeigarnik effect"). Don't use that one in marketing or a paper. Being told what to do makes people push back (Brehm, 1966), though in message studies the effect is small.
- **What changed:** the card asks and shows a free time, without a length. "Skip" became "I'm good", which covers "already did" and "not doing that". An interview's own time is always shown; it was being cut off.
- **Still to do:** the fun part. The words are lighter; the way a nudge arrives isn't special yet.
- **Would change our mind:** people not realising that **Plan it** puts it on their calendar.

### What Runa notices next comes from what people really forget · Dec 22

- **Decided:** two more things to notice. An interview on your calendar gets an hour to prepare, offered from five days before. A to-do with no day that has sat for over a week gets mentioned when you ask what you're forgetting.
- **Why:** things that tend to get lost: birthdays, meal prep, a package, the mail, and getting ready for an interview while assignments are due, when dates and times are easy to mix up. So an interview is always said with its day and time. Meal prep showed a gap: nothing in Runa brought up a to-do with no day.
- **One a day, taking turns:** reading out every someday would be a telling-off, and always the oldest would bury the rest.
- **Small fixes from the same list:** the mail and a package take half an hour, not two, and aren't offered late at night.
- **What Runa can't notice:** a package or the mail, unless you add it. That lives in email, which is for later. It also can't repeat a to-do yet, and meal prep and the mail are both things people do again and again.
- **Christmas and other holidays:** nothing. Runa shouldn't assume who celebrates what, or that someone still has a mother to buy for on Mother's Day. It was only the owner's example; what's on your calendar is enough (see *A party with presents*).
- **Our numbers, not a study's:** an hour, five days, a week. Check them with testers.
- **Would change our mind:** people finding the reminder about an old to-do nagging.

### Runa stands out by how it feels, not by being the only one · Dec 22

- **Decided:** another app doing something similar is not a reason to drop an idea. How Runa looks, feels and works is what should set it apart.
- **Why:** the owner: "two apps can do the same thing, but they can feel different." They picked the AI app they use every day for that reason, over others that do the same job.
- **What it changes:** an idea is judged by "is it useful, and does it feel like Runa?" and not by "does anyone else have it?"
- **Also from today:** explain every study in plain words the first time it comes up. A name alone explains nothing.

### "What am I forgetting?" · Dec 22 · the center of Runa, for now

- **Built:** ask Siri and Runa says what's coming that nobody has written down, then what has no time. One answer, only when asked.
- **Why:** the owner wants Runa to be "its own thing", "based in real research and a need", and not "a chat bot". Keeping a life running takes four kinds of thinking: seeing a need coming, finding options, deciding, and checking it got done (Daminger, 2019: a sociologist who interviewed 35 couples about the thinking behind running a home, so applying it to one person's life is our step). To-do apps start once you've done the first. Runa already does a small part of it, with packing and gifts.
- **Order:** what isn't written down comes before to-dos. The first version sorted by date and hid a birthday behind three to-dos already on the list.
- **Honest about its limits:** "nothing that Runa can see", never "nothing". People stop checking for themselves when a helper sounds sure (Parasuraman & Manzey, 2010).
- **The owner, after trying the idea on themselves:** "that could be it, like that really could be it."
- **Not decided yet:** where it lives on screen.
- **Would change our mind:** people asking once and never again, or being told things they already had in hand.

### Siri first, and no chat · Dec 22

- **Decided:** Siri before Apple's private cloud AI. Four short things to say, plus to-dos in your own words on iOS 27. Focus stays on calendar, time and day-to-day; email maybe later.
- **Why:** the owner: "I just want something that can make your day easier." The quickest use of Runa is not opening it.
- **What Runa can't keep, it says:** repeats and places are refused, and a left-out note is mentioned. Quietly dropping part of what someone said is worse than a no.
- **Not switched on:** to-dos in the phone's own search. It would help Siri find them, but it's a privacy choice, so it's the owner's.

### Dusk is Runa's dark theme · Dec 22

- **Decided:** at night the default look is deep purple, not black. The block at the top of Today is a sunset: purple down to amber, with a warm moon.
- **Why:** black with grey cards looks like many other apps. The evening sky is already the app icon, so the app and its icon are now one thing. The owner, choosing from four drawings: "something that is dark but pops and looks a little bit unique."
- **Also considered:** black as it was; black with a warm moon; Dusk with the mic button lit amber. The last one was a close second. It could come back as a theme of its own.
- **Stays true:** Runa follows the phone's light or dark setting. Every colour is tested for readable contrast.
- **Would change our mind:** people saying it's hard to read at night, or that purple looks like every AI app.

### When you talk, each to-do becomes a star · Dec 22

- **Decided:** the voice panel is your theme's sky. The moon comes up when Runa can hear you, swells with your voice, and the hills ripple. Each to-do it understands flies up and stays as a star.
- **Why:** the owner asked whether the voice animation matched the new themes. It didn't. It was a shaded ball, which every voice assistant has, and nothing else in Runa is shaded. Each movement now means one thing: I can hear you, you're talking, I understood that (visibility of system status; Nielsen, 1994).
- **Also considered:** recolouring the ball. Dropped: it would match the colours and still not be Runa's.
- **Would change our mind:** someone not realising the stars are their to-dos.

### Five whole themes, not looks and colours to mix · Dec 22

- **Decided:** Dusk, Tide, Grove, Ember and Midnight. Each sets everything together: page, cards, the colour you tap, a second light and a sky.
- **Why:** the owner: "if we just make 4 or 5 themes that just look pretty, all together, then we don't have to worry about having so many different choices." Seven looks and sixteen accents made 112 combinations, and most had never been looked at. Five can each be made good. People still get to say who they are (Marathe & Sundar, 2011).
- **Also considered:** keeping the accent list under "More". Dropped: a mix that looks wrong is Runa's fault, not the person's.
- **Kept:** anyone with an older look or accent keeps it until they tap a theme.
- **Would change our mind:** people asking for a colour that isn't there.

### Purple means tap, gold means soon · Dec 22

- **Decided:** the soonest to-do has its day in gold with a small clock. Every other day is plain grey. Purple is only for things you can tap and what you picked. (In the other themes: their light, and their colour.)
- **Why:** the owner: "I kind of liked it when it was gold." There was a reason to: in purple, "By tomorrow" looked like "Free time", which is a link. The clock means nobody has to rely on colour alone (WCAG 1.4.1). By day the words are dark and only the clock is gold, because gold words on white have to be brown to be readable.
- **Also considered:** a clock on every row. Dropped: five clocks say nothing.
- **Would change our mind:** show someone the screen for five seconds and ask what "By tomorrow" means. If they can't say, it isn't clear enough.

### Moonlight is the second colour · Dec 22

- **Decided:** in Dusk, icons and the moon have a warm light in them. Icons are two-tone. Every theme has a second light like this.
- **Why:** purple alone is common. The warm light is what makes it Runa's.
- **Also considered:** a colour for each kind of event. Dropped: people would have to learn a code.
- **Would change our mind:** anyone reading the amber as a warning.

### To-dos have their own block, with the day under the name · Dec 22

- **Decided:** Today is two blocks. First what happens when, then **To do**. A to-do's day ("By tomorrow") sits under its name.
- **Why:** "Needs a time", a small grey "Tomorrow" and the name read as one odd sentence. "Tomorrow" sat where events have their time, so it looked like when you'd do it. Now the left side always means when something happens.
- **Would change our mind:** people scrolling past the to-dos, since they start lower on the screen.

### Week names one day in its title · Dec 22

- **Decided:** the busiest day by hours shows only when the title names no day.
- **Why:** "One heavy day: today" sat above "most tomorrow (5h)". Both were true, since a day can be heavy for its shape and not its hours, but together they looked like a mistake.

### iPhone only for the first release · Dec 22

- **Decided:** iPad, Mac and Vision Pro come later.
- **Why:** on an iPad, Runa runs as a stretched phone screen. Adding iPad later is easy; removing it after release isn't.

### Apple's private cloud model, off until you turn it on · Dec 22

- **Decided:** wanted, for reading long messy lists. Not built. Nothing leaves the phone unless the person turns it on, and Runa says what is sent.
- **Why:** the model on the phone is small. Apple says requests to its private cloud aren't stored.
- **Open:** what to use it for beyond lists, and how to word the privacy promise. See `Docs/AppStore.md`.

### "By Friday", never "due" · Dec 22

- **Why:** "due" sounds like school, and it was untrue half the time. Groceries tomorrow is a day you picked, not a deadline.

### Runa brings up what an event needs · Dec 22

- **Decided:** a trip brings up packing, with more time for longer trips. A birthday brings up a gift. One at a time, never from a private event.
- **Why:** it's the point of Runa: knowing what you'll need before you do. Remembering to do something later is easier when something brings it up at the right moment (McDaniel & Einstein, 2000).

### Setup doesn't ask your work hours · Dec 22

- **Decided:** work hours are in Settings, and Runa hints at them when someone passes on a weekday daytime.
- **The cost, known:** until they're set, 73% of the times offered to a 9-to-5 fall in work or the commute.
- **Would change our mind:** testers getting times during work and not finding the setting.

### Today says one thing first · Dec 21

- **Decided:** one block at the top with what matters now, then the day.
- **Why:** people should open Runa, know what's next, and leave. Fewer choices take less time to decide between (Hick, 1952).

### No "Tight" or "Overdue" · Dec 18

- **Decided:** only the most pressing to-do gets the accent colour.
- **Why:** when every row is flagged, none stands out (Ancker et al., 2017), and a list of verdicts is a reason not to open the app (Sirois & Pychyl, 2013).

### Slate with Iris is where Runa starts · Dec 18

- **Why:** the brown default looked wrong on white, and Iris is the colour of the icon's sky.

### Runa doesn't score your day or guess how hard things are · Dec 15

- **Why:** a score is one more thing to live up to, and a wrong guess about your own work costs trust.

### The AI runs on the phone · Dec 14

- **Why:** a calendar says a lot about a person. Runa works the same without the AI, only plainer.

## Parked

Good ideas for later, with what we know so far. Not promises.

### Booking links

- **What it is:** a link somebody opens to book time with you, like Cal.com or Calendly.
- **Why it's parked (the owner, Dec 27):** "We don't want to make something like that, although that could be something we add in the future." It needs a server and accounts, and Runa has neither.

### Four new themes

*Turned down on Dec 27: "They don't really fit with Runa." Eclipse's black and white went to New Moon. Still parked: dragging the light, which isn't tied to a theme.*

- **What it is:** a working mockup of Today, Week, talking and the theme page, by day and at night, next to Nightfall as it is now. In each theme the picture at the top *is* your day, so it carries information and isn't decoration.
- **Signal** (for Harvest): graphite, orange and volt. The sun's path is a time scale, and your booked hours stand under it as blocks. Week is a wall of hours.
- **Fathom** (for High Tide): a sea chart. Busy hours are shallow water, and your day is the course through it. Week is a tide table.
- **Ridgeline** (for Seedtime): seven mountain ridges, one for each day. The busier the day, the higher the ridge. Tap a ridge to open that day.
- **Eclipse** (for New Moon): only black and white. Rays around a covered sun are your booked hours. Week is seven orbits.
- **New: drag the light.** The light in the picture is the time it is now. Drag it and Runa's sentence answers for that time: "At 3 PM, Design review, until 3:30 PM." Let go and it's now again. It works with the arrow keys too. The point is to check a time without opening the day.
- **How it moves (the owner, Dec 26, with a film of small cards):** "This is the level of animation I expect from you." What we took from it: nothing moves for show. One tap changes the words, the picture and the day together, and then everything is still. Words that stay the same don't move. Each theme moves in its own way. With Reduce Motion on, things change without travelling.
- **Easiest and hardest to read:** when 92 people read daily patterns online, a plain bar chart along 24 hours was more accurate, quicker and better liked than round, clock-like charts ([Waldner and others, 2019](https://arxiv.org/abs/1907.13534)). We read the summary, not the whole paper. Signal is closest to the one that won. Eclipse is closest to the one that lost, so its sentence sits in the middle and a plain list follows. Test that one hardest.
- **What it costs:** four layouts to build, and every later change to Today or Week done five times and checked five times. One or two new themes first is the safer order.
- **Fonts:** all of them are free to ship in an app (SIL Open Font License).
- **Not tested:** a real phone, VoiceOver, large text, a very full day or an empty one.
- **Keep away from Sunflower:** a thin book serif, a warm brown glow and a dotted globe are theirs. One idea of theirs worth trying later: in a long sentence, only the words that matter are bright.
- **What it rests on:** the owner's taste, and the one study above. No tester has said anything about themes yet.

### Runa in graphite

- **The owner, Dec 26:** "Let's do a prototype of what we currently have but in different fonts and colors, for example do something in graphite, signal orange and then a slight neon green or volt color. Change the icons to be minimal tech and the drawings to technical animations instead."
- **What it is:** a working mockup of Today, Week, talking, a runway and the theme page, laid out as the app is now. Four sets of type (wide, square, machine, and what we have) and three mixes of the same colours, by day and at night. Left out: "Find times for these", Reminders and the to-do's own page.
- **Each colour has a job.** Orange is what you tap, your own to-dos, and the dot in each icon. Volt is the light in each drawing (the time now, what it heard, how far you've got) and the to-do that's soonest. Volt can't be read on a light page, so by day it only sits on graphite.
- **Icons:** one thin line and one solid dot.
- **Each drawing says one thing.** Today's is the sun's path, with the light at the time it is now and your events along the ground. The voice line moves with your voice, then marks what it heard. A runway is a line that fills in as you finish steps. The hatching stays, from almanac print to technical drawing.
- **What to watch:** Structured is the orange planner, so orange with nothing else going on would look like theirs. Black, orange and dials was turned down before as too much ("flight deck"), so it's one drawing to a screen and no gauges. The voice line is closer to what other voice apps have than the sunrise is.
- **What it rests on:** the owner's taste, and one study on type. In a driving simulator, men spent 10.6% less time looking at a menu in an open, rounded typeface than in a square one; for women the difference was small or not there ([Reimer and others, 2014](https://dspace.mit.edu/handle/1721.1/96509)). It was one pair of typefaces, read in a car, so it's a reason to be careful: a square face can say the big line, never the small text.
- **Fonts:** all of them are free to ship in an app (SIL Open Font License).
- **Where it stands:** a mockup. No code changed.

### Designing from old tech

- **The owner, Dec 26:** "People are yearning for that 2000s Y2K feel and even like old iPods and zunes. All of our old devices that had excellent UX and design feel." It's mostly for a future project: "I am not saying we should redesign this entire app."
- **First try:** the same Saturday three ways (a wheel and a list, big words, a see-through day), and today's Runa with a wheel for picking a time. The owner: "They are cool but we'd need to modernize them and create our own style using both." So the wheels and the plastic are out.
- **Second try, "almanac tech":** the owner's name for it. "I feel like that's what dune computers interface would look?" One lit window in the middle of a plain page. Your day slides through it, and whatever's in it is big and lit. The button in the window does the one obvious thing. A thin engraved scale shows where you are in the day. The same parts work for a week, a list, your voice, and a music player.
- **What it keeps from old devices:** one way to move everywhere, the thing you're on is the thing that's lit, and a tick for every step. Your thumb moves the list from below, so it never covers the answer (that's what sank the day graphic on Dec 22).
- **What it gives up:** you see one thing well and the rest small. On a day with a dozen things, a plain list is quicker to scan. Test that before it goes near Today.
- **The whole app, drawn that way (Dec 26):** the owner asked "how would you change the entire app if you had to prototype that." Every screen became the same screen: the day, the week, a trip, packing, settings and setup are all one list sliding through the window. "What am I forgetting?" sits at the top of the day with a number beside it. Picking a time is sliding through the times you're free. When Runa isn't sure, it asks where the page's sentence is, and the answers slide through the window. It works in all five themes.
- **What that didn't solve:** a very full day, fixing a word Runa heard wrong, typing instead of talking, the largest text size, and VoiceOver.
- **Where it stands:** a mockup, and not for Runa (the owner, Dec 26). It's saved for a future project. No code changed.
- **What it rests on:** the owner's own taste, and one small lab study. In [earPod](https://www.dgp.toronto.edu/~sszhao/earPod.html) (Zhao and others, 2007) people using a round touchpad that spoke each choice were as accurate as with an iPod-style menu, and faster after about 30 minutes. It was a real touchpad, so all it tells us is that one control with good feedback gets quick with practice.
- **Not the look.** Apple [pulled an app](https://gizmodo.com/apple-kills-app-that-made-iphones-look-like-ipods-becau-1840482716) in 2019 that, by its developer's account, looked too much like an iPod.

### When there's no room left in the week

- **Seen in a check, Dec 25:** with every evening taken, Runway names the to-dos that had a day and can't fit, then offers only "Got it". It says nothing about the ones with no day, though the button had just offered to lay them out. It's true, but it leaves you nowhere to go. A way forward (drop one, a shorter time, next week) would help. Nobody has asked for it yet.

### A second look at the design, and pictures drawn by hand

- **The owner, Dec 24:** "I think we should keep our direction we have now", but before release "just take a look at it again and see what makes sense" for the people who'll use it. And the pictures "look a little bit unpolished... maybe I need to draw them or something."
- **What we don't know:** who'll use it, beyond people with a lot going on. So testers get asked how it looks and feels before anything changes.
- **If the owner draws them:** one theme first, Nightfall. Hills, sun or moon, and stars on separate layers, as vector shapes, so they can still move and take each theme's colours.
- **When:** after voice works on a real phone, and before the App Store.

### Studying how people use Runa

- **The idea (the owner, Dec 24):** make the agent and the app, then study what happens between people and it. "The only way I could do that is if I send out surveys, because I can't read the data." Set aside for now.
- **It's more possible than that:** Runa not collecting anything doesn't stop somebody handing it over. In a study, people agree first, see what's in it, and send it themselves. It's called data donation (Gomez Ortega, Bourgeois & Kortuem). Interviews and a short diary work too.
- **What it would need:** a screen that shows exactly what would be sent, counts instead of names, and a university's ethics review if it's for a degree or for publishing.

### Posting about it

- **The plan (the owner, Dec 24):** post about building Runa, "probably" from February or later, once it's more polished. "I'm going to have to put myself out there."
- **What helps now:** the portfolio page in Notion stays true, and the story is written down as it happens.

### Waiting for the AI

From the owner, Dec 23. Each needs something that can understand a week, not just add it up.

- **Ideas for an empty day.** "If we see somebody has nothing to do on a Sunday, maybe we should suggest certain things."
- **Worth knowing, written by the AI.** Things that are "actually insightful based on what it's seeing." Until then it only says what the calendar can prove, and it goes if that isn't useful.
- **A runway by voice.** "I'm at the grocery store really quick... Make a runway of this."
- **How long things take.** Only if it can do better than an hour.

### What else Apple has that Runa could use

The owner, Dec 22: look at "what other apps or services Apple has" that could help guide someone. Each one asked for on its own, and off until turned on.

- **Travel time (Apple Maps). My pick for next.** An event has an address, so Runa could see that a 30-minute gap needs 40 minutes of driving, and say so before you plan into it. Needs your location, or where you're leaving from. The address goes to Apple.
- **Share to Runa.** The Share button in any app: a text, an email or a page becomes a to-do. No permission at all, since you hand it over yourself. Apps can't read Mail, Messages or Notes, so this is the honest way in.
- **The camera.** Point it at a flyer or a syllabus and get the dates. Read on the phone. Later.
- **Weather.** Nice ("rain at 5, when you're walking home"), but nobody has said they forget things because of it. Later, if testers ask.
- **A real alarm (AlarmKit).** It gets through Silent and Focus. That's an order, not a nudge, so only for something a person marks as can't-miss.
- **Contacts.** Not needed: birthdays already come through the calendar.
- **No: Health and Screen Time.** Health is close to medical, and Screen Time is watching other apps. Both are against Runa's own rules.

### A list you can take into the store

*Dec 26: now part of "A quick list", above.*

- **Where it came from (the owner, Dec 22):** out Christmas shopping, "oh wait, I gotta go to the grocery store, but I don't have a list." They'd like a quick checklist, with progress on the Lock Screen or at the top of the phone.
- **What the iPhone allows:** yes to both. It's called a Live Activity: it sits on the Lock Screen and in the Dynamic Island for up to 8 hours, and it can have buttons, so ticking things off there works. Apple suggests keeping it to one button.
- **What to watch:** Apple's Reminders already has a grocery list that sorts itself into aisles, free. A plain list in Runa would be a weaker copy.
- **What only Runa can do:** notice. Groceries is on your day and there's nothing written down for it, so Runa asks before you go: "Groceries today. Want to start a list?" That's "What am I forgetting?" again.
- **Smallest version:** say the items in one go, tick them off, "4 of 9" on the Lock Screen. It belongs to the Groceries to-do, and closes with it.
- **Not part of Runway:** Runway finds time for things. This is what you do once you're there. One word for both would blur it.
- **To find out in the test:** how many people go to the shop without a list, and what they use now.

### A short run of small things

- **The idea (the owner, Dec 22):** several small to-dos pile up, and Runa offers to knock them out in one go: "boom, boom, boom… or is that too pushy?"
- **What the research says:** be careful. People already drift to small things that feel urgent over big ones that matter more (Zhu, Yang & Hsee, 2018, five experiments). Emergency doctors picked easier patients when it got busy; it felt faster and turned out slower (KC and others, 2020).
- **So if we build it:** only a few at a time, only things that take minutes, only when nothing bigger is waiting for that time, and as a question. That keeps it from being pushy, and from being a way to avoid the paper.
- **Might be what "Runway" is really for:** short, quick, and then you're off.
- **For interviews:** use the 2018 study. One author of the 2020 one, Francesca Gino, had other papers retracted over data problems. We haven't checked whether this one is affected.

### What Runa sounds and feels like

- **The idea (the owner, Dec 22):** Sunflower's "micro animations, sounds, overall feel" are nice. "No need to copy but it's good inspiration."
- **What Sunflower does, measured from the owner's recording:** about seven sounds in 100 seconds. Opening the assistant plays rising notes (0.9 seconds); closing it, one short note. The day's summary arrives on a low, soft chord. Settings get one note. Moving between tabs and picking a theme are silent. New things fade in where they'll stay, one just after another.
- **And where it stutters** (the owner: "I did notice it was a bit laggy tho"): most of it runs at a smooth 60 frames a second, but opening the assistant drops to about 33, dragging the sky slider to about 39, and changing the app icon to about 25. Recording the screen may add a little of that.
- **Why it matters (the owner):** "Those little micro interactions are what makes an app feel polished to me."
- **What Runa has now:** no sounds. Taps you can feel, only for things you just did. Motion of its own: the moon rises as the next thing gets close, and Runway lands one piece at a time.
- **If we build it:** three sounds at most (something added, something finished, Runway landing), made for Runa, one family. Only for things you just did, never to get attention. Silent when the phone is, with a switch in Settings. And nothing ships that drops frames on a real iPhone.
- **What the research says:** polish comes second. In a lab study with 80 people, a better-looking shop didn't seem easier to use, but a frustrating one was rated uglier afterwards (Tuch et al., 2012). An older study of ATM screens found looks did sway how easy they seemed before anyone used them (Kurosu & Kashimura, 1995). So: fast and clear first, then sound.
- **For themes:** what makes theirs easy is a small picture of the real screen that changes as you tap. Ours changes the whole app, but you're looking at Settings when it happens. A small Today at the top would fix that.
- **Three samples made Dec 22** (not in the app): one for adding, one for finishing, one for Runway landing. Made from scratch, one family. The owner on the first set: "They are okay, I'd like them a bit more subtle." The second set is about 7 decibels quieter and a third shorter, starts softer, and has fewer notes. The script and sounds are in `Design/Sounds`.

### Runa's own micro interactions · the sounds, and the rest

- **When (the owner, Dec 22):** "Just add that to future development." The first one moved up on Dec 23 (*The second colour lands*), and lists and Runway got theirs on Dec 26 (*Every motion does a job*). The sounds still wait.
- **The idea (the owner, Dec 22):** "We also need our own micro animations... those tiny animations that are subtle but impactful." They noticed them on another app's bottom menu.
- **The design term:** microinteractions (Dan Saffer's book): something sets it off, a rule decides what happens, and feedback shows you it worked. The feedback is the animation, the sound or the tap you feel.
- **What Runa has now:** buttons dip when pressed, the circle fills when you finish something, Runway lands one piece at a time, the moon rises as the next thing gets close.
- **The test for any other:** it has to show that something happened. If it only decorates, leave it out.
- **Sounds go with vibration (the owner, Dec 22):** "Pair them with haptics." Runa already vibrates at all three moments, so the work is matching each vibration to its sound, not adding more.
- **Proposed pairs:** adding, one soft tap on the note. Finishing, two light taps, the second a little firmer, on the two notes. Runway, a tiny tap as each piece lands, then one soft tap as it settles. Movement, sound and touch land at the same moment.
- **Each has to work alone.** With the phone on silent, the vibration does the job. With vibration off, the movement does. The sound is never the only sign something happened.
- **How to check:** only on a real iPhone. The simulator and a web page can't show how it feels.

### Runa's name

- **The owner, Dec 27:** change it. "There's a Runa day planner app that's already out, or like a very, very similar kind of name." And: "smash two things together that we do."
- **What we know:** the closest planner we found is Nura, an [AI daily planner](https://apps.apple.com/us/app/nura-ai-daily-planner/id6812518379). It's Runa with two letters swapped. Runna, one letter away, is a big running app.
- **One word (the owner, Dec 27):** "I would love to have just one name that makes sense, even if we have to make up a word." So no "Runa: Day Planner" on the phone. The App Store still gives us a separate line under the name for what it does.
- **What a name has to pass:** say it once and somebody can spell it. Siri can hear it ("What am I forgetting in ..."). It isn't already an app like ours. It fits the job without explaining it.
- **Proposed: Sparemind.** Spare time and (re)mind. It also reads as a spare mind, one that remembers for you, which is what we think people pay for (Masicampo & Baumeister, 2011: a plan for something unfinished stops it getting in the way). The nearest names found are SpareMin, a phone call and podcast company, and a small developer project called SpareMind.
- **The owner on Sparemind, Dec 27:** "that's a good name," and "we don't need to rush the name change." So nothing is renamed yet, and it's the one to beat.
- **Also standing:** Beforget (before and forget): the clearest about the job, but heard wrong easily, and close to Deforget. Mindahead (mind and ahead): plain, in a crowd of planners ending in Mind. Foreday (before the day): fits the skies, but sounds like "four day".
- **Out, already in use:** Daycatch (a Mac app that makes calendar events), Foremind, Calmind, Remindful, Offmind. Unforget is too close to Unforgetful.
- **Not checked:** the App Store's own search, web addresses and trademarks. All three before anything is renamed.
- **What changing it costs:** the name on the phone, the words Siri listens for, the README, the icon's label and the site. The hidden id and the iCloud store keep their old name, so nobody loses anything.

### Runway's name

- **The owner, Dec 27:** there are "probably companies that already have Runway". There are. The best known makes [AI video](https://apps.apple.com/ca/app/runwayml/id1665024375).
- **How much it matters:** less than the app's name. It's a label on one page, not what people search for.
- **Proposed: no name at all. Call it "Get ready".** The button that opens it already says "Get ready for this", so the page would say what you tapped. One more word to learn goes away.

## What people told us

One row for each thing someone said or did, in short. Nothing personal. "Seen" is for something you watched happen, which counts for more than an opinion (Nielsen, 2001).

| Date | Build | Said or seen | What they said or did | What we did |
|---|---|---|---|---|
| Jan 2 | 40 | Said | The page a day opens in Week is hard to read, and only black and white | One list with color (*One day is one list, with color*) |
| Jan 2 | 40 | Said | Likes the underlined words, and expected a tap to open something | It opens a card (*An underlined name opens a card*) |
| Jan 2 | 40 | Said | Shouldn't have to ask what they're forgetting, or see a button for what's sent | Runa looks by itself (*Runa brings it up, and nobody has to ask*) |
| Jan 2 | 40 | Asked for | A smart button like Sunflower's, with the sun | Built (*The sun opens a short menu*) |
| Jan 2 | 40 | Asked for | Settings' gear turning when it's tapped | Built |
| Jan 2 | 40 | Used it | Voice works well, and could do more | Finishes, moves and removes to-dos (*Voice can change what's on your list*) |
| Dec 31 | 39 | Seen | In Eclipse, a switch that's on is white on white, so on and off look the same | Fixed for every switch (*A switch you can read in every theme*) |
| Dec 31 | 39 | Seen | Setup still shows the old day arc | Today's sun, changing color (*Setup's example uses Today's sun*) |
| Dec 31 | 38 | Used it | Voice works well on a real phone | Nothing to change |
| Dec 31 | 38 | Seen | One holiday showed four times, once for each connected calendar | Shows once. Three more calendar problems fixed (*The same holiday shows once*) |
| Dec 31 | 38 | Asked for | A quick list that lands on the Lock Screen by itself, to tick off in the store | Built (*"Quick" puts a list on the Lock Screen*) |
| Dec 30 | Pictures | Said (the owner) | "I want eclipse to be the default base theme as well it looks so clean" | Runa starts in Eclipse |
| Dec 30 | Pictures | Said (the owner) | "Should it be a sun during the day?" It already was a sun, and looked like a moon | Redrawn as a sun with rays, picked from four |
| Dec 30 | Pictures | Said (the owner) | "Wow that moon you made that changes colors is awesome. The current design needs that and more color accents, just enough to add some depth." | Eclipse's three colors, one for each sort of to-do |
| Dec 28 | Prototype | Said (the owner) | "This is much much better I also find myself using init.habits lately it's pretty good." | The opening gets built. What init.habits does well is in `Positioning.md` |
| Dec 28 | 37 | Said (the owner) | "Why is labeling a workout as private? ... why even have private at all?" | The label is gone. Every event shows its name |
| Dec 28 | 37 | Said (the owner) | "It's just not alive right now. It's not changing quick enough." And: "it's okay, but I still don't feel like it's sending the right kind of nudges... especially not something that people will want to pay for." | Used the app as a stranger would, at seven moments of a made-up week. A prototype of a different opening, for the owner to react to. Nothing changed in the app yet |
| Dec 28 | 37 | Seen (the owner's screen) | Two to-dos offered the same time. After taking one, the other still offered it | Fixed: one list of held times that every screen reads |
| Dec 27 | 36 | Said (the owner) | Voice "just doesn't work. It crashes... It's expecting a list each time... it'll just cut off while I'm talking." | Found and fixed a crash, Done ends it, one thing unless you say otherwise. Not on their phone until the next build |
| Dec 27 | 36 | Seen, then said (someone who picked up the owner's phone) | Didn't understand why one to-do with a far-off date was the main thing on Today. Also asked for priorities and more balance: not everything is urgent or needs a time | The card says why. No rush was already built from the same feedback. "This one matters" is proposed |
| Dec 27 | 36 | Said (the owner) | "I want it to feel like it molds to the person that needs to use it." | Three proposals, above |
| Dec 27 | 36 | Said (the owner) | "I think our main thing is, like, what are you forgetting?... iOS reminders on crack... just sends you things at the right time." | Compared with the apps that remind, in `Positioning.md` |
| Dec 27 | 36 | Said (the owner) | "We just need to use plain language as much as we can, and just be concise." | First pass: 54 lines |
| Dec 27 | 36 | Said (the owner) | "It's still worth having on there. It's just not something that I want popping in front of my face, that I have to buy a microphone." | **No rush**: kept on Week, never brought up |
| Dec 27 | Pictures | Said (the owner) | "I'm not feeling the names outside of Nightfall... Seed Time just sounds weird." | Blue Hour, Daybreak, Golden Hour, Eclipse |
| Dec 27 | Pictures | Said (the owner) | "It would be nice if it's talking... if it flipped from the green to the blue to the red... Just that little outer ring part." | Eclipse's ring changes as Runa hears you |
| Dec 27 | Mockup | Said (the owner) | "Let's pull that beautiful motion that you added to those other designs... That was beautifully done." | The motion is in the app, for all five themes |
| Dec 27 | Mockup | Said (the owner) | "The other ones don't really fit with Runa... We can upgrade those instead of starting over." | Dropped the four new themes. Upgraded the ones Runa has, in Runa's own layout and type |
| Dec 26 | Mockup | Said (the owner) | "I like the Runa theme and type. But some of the others are weak." | Nightfall stays. The other four start over, as a mockup first |
| Dec 26 | 36 | Said (the owner) | "The voice agent doesn't work... it's always looking for a list... Not everything requires a date and a time." | Started over: the AI decides, from one thing up, and no time is pushed |
| Dec 26 | 36 | Said (the owner) | "Maybe it'll ask a question or two if what you said doesn't make sense... in text. That way you're not just going back and forth with it like a chat bot." | One question on the card, answered with a tap |
| Dec 24 | 32 | Said (the owner) | "The voice section might have to be in AI... It's pretty bad. It just doesn't work the way that I need it to work." | The phone's own AI sorts what you say |
| Dec 24 | 32 | Said (the owner) | "I do like what you did with the voice, where it adds like the stars... I like little tiny interactions like that... we should continue to do things like that." | Kept. The next one is what finishing a to-do feels like |
| Dec 24 | 32 | Said (the owner) | "Where it says groceries from yesterday and new date… it just looks off." | Buttons in their own column, on the right |
| Dec 24 | 32 | Said (the owner) | The bottom menu "is just a straight line. It looks a little weird." | The line rises over the mic |
| Dec 24 | 32 | Said (the owner) | The pictures "look a little bit unpolished." | Parked: a second look, and maybe hand-drawn |
| Dec 23 | 32 | Said (the owner) | "It is saving, but like it's not changing in the app." | One place for a to-do's day and time |
| Dec 23 | 32 | Said (the owner) | "It says I have 7 hours free for 3 to-dos. Like, why is it saying I don't have enough time?" | Runa doesn't guess how long things take |
| Dec 23 | 32 | Said (the owner) | "The information is very scattered... I think the biggest issue with this app is spacing." | One line per to-do; one set of gaps |
| Dec 23 | 32 | Said (the owner) | "It turns off really fast." | It waits for real quiet |
| Dec 23 | 32 | Said (the owner) | "You can barely see that gray." | A day's fill in the theme's ink |
| Dec 23 | 32 | Said (the owner) | "It's kind of taking up a lot of space, and it kind of tightens the screen a bit." | Shorter bottom menu and top |
| Dec 23 | 32 | Said (the owner) | "Runway is cool... when we get done with it, where is it going?" | You can see your runway after you add it |
