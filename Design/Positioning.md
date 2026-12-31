# Where Runa sits: compared with Hark (December 2026)

Hark Pro (launched October 2026) is a general AI assistant that acts for you: it flags things in your email, books things and operates websites. Runa is narrow on purpose: it shows your load coming and suggests one thing at a time.

Sources were coverage and reviews (TechCrunch, Fast Company, TechRepublic, Startup Fortune, The Rundown and others), read through search summaries, not first-hand use.

## Taken from Hark

| Hark | Runa's version | Why |
|---|---|---|
| Flags something, does most of the work, you make the final call (the oil-change booking) | "When to do 'Essay'" offers up to 3 free stretches on different days; one tap adds it, with Undo | Runa suggests and the person approves (Parasuraman, Sheridan & Wickens, 2000). Choices keep the decision with the person. |
| Proactive, unprompted | Unchanged: one evening summary and insights you open yourself | Interrupt at natural breaks only (Adamczyk & Bailey, 2004); act unprompted only when the value beats the cost of interrupting (Horvitz, 1999) |
| Onboarding praised | After connecting the calendar, show one real insight about the coming week before asking for anything else | Value before effort |
| Email surfacing ("unanswered", "overdue") | Later, opt-in: deadlines from email as suggested to-dos | Shows demand. Hark also shows the trust cost. |

## Deliberately not taken

- **Broad access up front** (email, calendar, payment card). Coverage calls it a bigger trust request than rivals have made, "strong on paper but still unproven". Runa runs on the device, stays narrow and shows its working.
- **Acting on its own** (operating websites). Reviewers found it sometimes slower than doing it by hand. A helper that's slower than you has negative value.
- **Panels and open chat.** They're against Runa's rules, and Runa would become a weaker copy of Hark.

## For the thesis

The same week seen by two designs: an agent that does as much as possible for you, against a calm tool that stays in the background until you need it (Weiser & Brown, 1996) and suggests while you approve. That contrast is a sharper research question than "is Runa useful?"

# Orivo and Composed (Dec 23, 2026)

The owner, after seeing many planners being built: "They are helpful but not smart in a way that matters to the user." Checked against two. Sources are the makers' own pages and store listings, read through search summaries. We haven't used either app.

| | Orivo | Composed | Runa |
|---|---|---|---|
| What it does | Shows tasks and calendar on one timeline | Writes a few prep steps for each event you add, and says when to leave | Reads the week, says what's coming, and finds time for what's unfinished |
| Who does the noticing | You | The app, one event at a time | The app, across the whole week |
| Price | $3.99 once | Free for 5 events, then $5.99 a month | Not decided |

- **The owner is right about Orivo.** It's tidy, and it waits for you.
- **"Nobody is trying to be smart" isn't true.** Composed is close to what Runa does with trips, birthdays and interviews, and it covers more kinds of event. Runa knows three.
- **Where Runa can be different:** more steps isn't more help. Runa brings up one thing, at a time you can do it, after looking at what else is on that day, and never brings it up if it's already on your list.
- **Our test for "smart":** you had forgotten it, it matters, and there's still time to do it. All three, or Runa stays silent. The 6 in 10 question to testers measures the first.
- **Worth borrowing later:** Orivo reads a shift or class timetable from a photo. That would fill in work hours for people whose shifts change. Parked until a tester has that problem.

# Exoplan, and whether Runa's AI should have its own name (Dec 24, 2026)

The owner asked about "Xplo plan" (most likely Exoplan, by its sound and because its assistant has a name), and whether Runa should name and train an assistant too. Read through search summaries of Exoplan's site and store pages. We haven't used it.

| | Exoplan | Runa |
|---|---|---|
| The idea | Reads sleep and heart rate, predicts your energy, and plans your day around it | Reminds you of what you'd forget, and finds time to do it |
| The AI | "Pathfinder": you type or say what you want, it changes the calendar, and a screen shows what will change first | Works in the background. No chat |
| What leaves the phone | Requests go to OpenAI. Recent health data goes to Exoplan's server, which it says doesn't store it | Off until you turn it on, shown first |
| Price | Pathfinder is in Pro. Their own pages disagree: $4.99 or $9.99 a month | Not decided |

- **Not worth following:** planning by energy needs Apple Health, which we've parked, and a guess about how you'll feel.
- **Worth noticing:** their latest notes say the confirm screen "now shows exactly what will change". Runway's draft already does that.

**Naming the AI. Proposed, the owner hasn't decided: no second name.** Runa is the name.

- **For a name:** people like a chatbot more at first when it seems human, and they're drawn to try things that sound capable (Khadpe et al., 2020).
- **Against:** the same study, with 260 people and the same chatbot described in different ways, found that the more capable it sounded, the worse people judged it after using it. In about 35,000 real customer chats and some experiments, a human-like chatbot made people who were already angry less satisfied, because they'd expected more of it (Crolic, Thomaz, Hadi & Stephen, 2022). Seeming more human doesn't reliably make people trust it more (arXiv 2512.17898, 2025).
- **The limit of that:** those are chatbots. We found no study of a planner with a named assistant against one without.
- **What would change our mind:** testers who go looking for someone to talk to, or who don't notice that Runa did anything for them.

**Training it. Proposed:** don't train a model. Write its instructions and examples, and let it learn from your answers on your phone.

- **Training** changes the model itself, with hundreds of examples or more. **Instructions** are a page it reads each time. Runa has those already: the four checks in `OutsideAsk.instructions`, and three short ones for Apple's model on the phone.
- **Corrected the same day:** this page first said Apple lets apps train an add-on for its model. That seems to have ended with iOS 27. Apple's page for it now goes to a general one, and developers quoting Apple say its last version doesn't work with iOS 27. Not checked in Xcode.
- **Exoplan** sends requests to OpenAI's model, so it's most likely instructions there too. That's a guess. We can't see inside.
- **What's worth the effort instead:** a set of real and made-up weeks, with what a good reminder would have been for each, and which ones deserve silence. Then any change to the instructions can be tested. The Gemini trial's two weeks of notes are the start of it, and Apple's Evaluations framework (iOS 27) can run it.

# Things (Dec 26, 2026)

The owner wanted to see what it's doing, because it's "on a bunch of lists and clearly it did something well." To know what's out there, not to build from it. Read through search summaries of press, store pages and the makers' blog. We haven't used it for this.

| | Things | Runa |
|---|---|---|
| The idea | A place to keep everything you have to do, in projects and lists | Reminds you of what you'd forget, and finds time to do it |
| Your calendar | Shows events beside your to-dos | Reads the week and finds the free time in it |
| Who does the noticing | You, or an AI app you connect and ask | Runa |
| Price | Paid once per device: $9.99 on iPhone, $49.99 on Mac | Not decided |

- **Why it's on the lists:** Apple named it Mac App of the Year this month. Reviews keep praising the same things: how it looks and moves, how easy it is to give a to-do a date, that it stays in step on every device, and that you pay once. It got there by getting better slowly, not by starting over.
- **What people miss:** sharing lists, and anything that isn't Apple. Both are fine for Runa to leave out for now.
- **New on Dec 22:** version 3.26 lets ChatGPT and Claude work with your to-dos, as a public beta, off until you turn it on. Reports say the full version runs on the Mac, and the cloud one only adds to-dos for now.
- **What that means:** "an AI that can see my list" isn't special any more. You still have to ask it. Remembering to ask is the part people forget, and a reminder works best when something brings it up at the right moment (McDaniel & Einstein, 2000). That's Runa's side of it, and the 6 in 10 question is how we find out if it works.
- **Worth studying:** how little it takes to give a to-do a day, and how much it leaves off the screen.
- **Not to copy:** projects, areas and headings. They ask people to organise. Runa would become a smaller Things.
- **Runa's edge (the owner, Dec 26):** it finds free time, looks ahead, offers hints, and looks at *what* you're doing, not just when. "Maybe remember to pack because they're going on a trip."
- **Where to be careful with that:** no single part of it is ours alone. Composed writes prep steps for an event too. What we haven't seen in the apps we've checked is the whole of it: noticing, checking what's already on your list, then finding the time.

# Cal.com, and three that sound like us (Dec 27, 2026)

The owner asked what Cal.com is doing next to what we're doing, "to make sure that we are doing something that is at least a little bit different." Read through reviews and search summaries. We couldn't open Cal.com's own site from here, and haven't used any of these.

| | Cal.com | Runa |
|---|---|---|
| The job | Lets other people book time with you | Tells you what you're forgetting, and finds time to do it |
| Who it's for | Teams and businesses: sales, support, clinics, freelancers | One person and their own life |
| Your calendar | Checks when you're free, so a stranger can take that time | Reads what's coming, to work out what you'll need |
| Who starts it | The person who wants to meet you | Runa |
| Its AI | Answers the phone and books the meeting | Notices what's missing before the day comes |
| What it runs on | A server, accounts and links | Your phone. No account |
| Price | Free for one person, about $12 a person a month for teams | Not decided |

- **Not a rival.** Cal.com fills your calendar. Runa looks after you once it's full. Somebody could use both.
- **What we'd share is the calendar, and nothing after it.** Nothing we read says Cal.com looks at an event and asks what you need for it.
- **Booking links stay parked.** They need a server and accounts, and Runa has neither. Calendly and Cal.com already do that part well, and it's free for one person.
- **One thing to notice:** in April 2026 it closed its main code and [gave security as the reason](https://cal.com/blog/cal-com-goes-closed-source-why). Runa's code is public today. Whether it should be is still open.

Sources: [Vantaige](https://vantaige.io/ai-tool/cal-com), [Hypertools](https://hypertools.so/tool/cal), [Digi-tools](https://digi-tools.info/articles/calcom-review), [It's FOSS](https://itsfoss.com/news/cal-com-goes-proprietary/).

**These are closer to us than Cal.com is.** The owner called Runa "iOS reminders on crack... sends you things at the right time." Somebody shipped a version of that in August.

| | What it does | Who has to remember | Price |
|---|---|---|---|
| **Unforgetful** (August 2026, by the maker of Overcast, sold as "Reminders for ADHD") | Works on Apple's Reminders and keeps coming back until you do the thing | You write it down first | $19.99 a year in most reports, one says $14.99 once |
| **Deforget** | You keep a diary, and it turns what you wrote into reminders and events | You write it down first | Not checked |
| **Composed** | Writes prep steps for an event you add | It works from the event | Free for 5 events, then $5.99 a month |
| **Runa** | Reads the week, checks your list, and asks about what isn't there | Nobody. That's the point | Not decided |

- **"Reminders, but better" is taken.** Unforgetful has a well-known maker and press behind it. If Runa is described that way, that's what it's compared with.
- **The line only Runa has:** those two make sure you do what you wrote down. Runa finds what you never wrote down. "Maya's birthday is Saturday. Got a gift yet?"
- **So the claim to protect is the asking, not the reminding.** Every hour on snoozing or repeating alerts makes a smaller Unforgetful.
- **What would worry us:** Composed doing this across a whole week, or Apple doing it in Reminders.
- **We're not for one group (the owner, Dec 27).** "I don't really want to claim that this is good for any kind of group of people. I want to make an app that's good for anybody." So nothing on the App Store page, the site or in the app names a condition. That also keeps us clear of medical claims. The cost: "for anybody" is harder to sell than "for people like you", so the pitch has to be the moment ("your trip's on Friday and packing isn't on your list"), never the audience.

Sources: [TechCrunch on Unforgetful](https://techcrunch.com/2026/08/14/unforgetful-is-a-new-reminders-app-for-people-who-cant-stop-hitting-snooze), [9to5Mac](https://9to5mac.com/2026/08/14/unforgetful-is-a-new-app-from-the-creator-of-overcast-that-enhances-apple-reminders/), [AndroGuider](https://www.androguider.com/2026/08/marco-arment-launches-unforgetful.html) for the other price, [Deforget](https://apps.apple.com/us/app/deforget/id6788152459).

# init.habits (Dec 28, 2026)

The owner keeps going back to it: "I also find myself using init.habits lately it's pretty good." A habit tracker by one developer that looks like a code editor. Read through search summaries of [its own site](https://inithabits.com/) and [store page](https://apps.apple.com/app/id6761077074), not used by us.

| It does | For Runa |
|---|---|
| One look, all the way through. You'd know a screenshot of it anywhere | The same test for ours: cover the name, is it still Runa? |
| Finish something from the widget with one tap, without opening the app | **Worth taking.** Runa's nudge should be answerable from the Lock Screen and the widget: did it, plan it, not now |
| Every tap changes something you can see at once | What the new opening does |
| Streaks, and a heatmap of every day | **Not taken.** They suit something you do daily. Most of what people forget happens once, and a broken streak is a telling-off |
| Free for ten habits, then pay once or subscribe | Noted for when pricing comes up |

It isn't a rival. It's for what you already mean to do every day, and Runa is for what you'd forget.

# Google Calendar Goals (Dec 31, 2026)

You named a goal, how often and what time of day, and Google put it on your calendar. [Google took it out in 2022](https://9to5google.com/2022/11/03/google-calendar-goals-official/) and pointed people to repeating events. Read through search summaries, and we don't know why it ended.

| It did | For Runa |
|---|---|
| Found the time for you, from how often and when | The same two questions, no more |
| Put it on your calendar by itself | **Not taken.** Runa offers a time, and it's yours when you say so |

# What gets people to pay (Dec 24, 2026)

The owner: "marketing and functionality and taste are the three pillars of what makes somebody want to pay for an app," and "I want something that's going to be worth paying for." Numbers are from press, store pages and the makers' own posts, read through search summaries.

| | What we know | What we don't |
|---|---|---|
| **Exoplan** | One idea in a few words, "energy-aware calendar". The founder posts about building it, it was entered in RevenueCat's Shipaton contest, and a blog brings in searches. The AI is the paid part | How many people pay. One listing shows 3.6 stars from 11 ratings, so it's probably early |
| **Structured** | Over 1,000 downloads in its first month with no ads, then people sharing it, App Store features, and coming up for "day planner". About 15 million downloads now. The free app is useful, and Pro sells what saves repeating yourself: recurring to-dos, calendar import, replanning, AI | How many pay. Two pages say 230,000 and 500,000 |
| **Sunflower** | Two years of work, about 30,000 people on a waiting list before launch, $4.2 million raised. Free for one inbox, about $10 a month for more | How many pay. It launched this month |

**Why it's worth something to them.** The owner, Dec 26: "The psychology behind why something is valuable to that person is more what I care about than anything else."

- **Our reading, not a finding:** people don't pay for a list. They pay to stop holding it all in their head.
- **Unfinished things take up room, and a plan frees it.** Making a specific plan for something unfinished stopped it getting in the way of other things (Masicampo & Baumeister, 2011).
- **Only if you trust where you put it.** People who saved one file remembered the next one better, but not when they thought the saving was unreliable (Storm & Stone, 2015). A lab study with files, so an idea to test and not proof. If it holds for Runa, being right isn't one feature among many. Without it the rest is worth nothing.
- **Looks count too:** people judge the nicer-looking screen as the easier one (Kurosu & Kashimura, 1995). It gets you tried. Being right gets you kept.
- **How to find out:** ask people about the last app they paid for, and what was going on the day they did. What somebody did is better evidence than what they say they'd do.

**The three pillars hold up, with two missing.**

- **Function and taste:** what people get out of the free version predicts whether they'll pay (Tyrväinen & Karjaluoto, 2024).
- **Missing: trust.** In the same study, trust in the maker carries part of that. An earlier survey of app users found the same (PACIS, 2017). It matters more for an app that reads your calendar.
- **Missing: proof, early.** Most people who cancel a free trial do it on the first day (RevenueCat, 2026).
- **What to expect:** about 2 in 100 downloads of a typical freemium app pay within 35 days. So 1,000 downloads is around 20 people paying.
