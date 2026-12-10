# Runa

**On the App Store:** Runa: Day Planner — *Built on how attention works.* The name says what it is; the subtitle is a claim about how it was designed (the research credited below), never a promise of results (App Store Review Guideline 2.3.7: accurate metadata). Bundle ID and App Group stay `com.runaOS.Runa`.

A calm iPhone and Mac app that reads your calendar and tells you how heavy your day really is, then learns what "heavy" means for you.

This is **Runa v0.6**. It works from day one with nothing to log. **What Runa is for, in one line: it plans tomorrow with you, the night before, in under a minute.** Every number comes from plain rules you can read in `Sources/RunaCore/`; where Apple's on-device model is available it helps with three narrow jobs (below), and Runa works the same without it.

## What it does

- **The day card.** The rest of today during the day, tomorrow from your evening hour (19:00 by default). It describes the day so you can picture it, not as a percentage:
  - **Its shape** as the headline: "Packed morning, open afternoon and evening." Each part of the day gets a word for how much of it is booked (packed 70%+, busy 40%+, light 10%+, open; our cut-offs).
  - **A timeline strip** of your waking hours: events filled, hard ones and deadlines in salmon, private ones faint, free stretches still ahead as dashed outlines, now as a tick.
  - **Up to four facts:** when it starts (or what's next), any 3-hour stretch with no break, the longest free stretch, what's due, when it ends.
  - **One plan:** the most pressing open to-do in the longest free stretch, e.g. "Put 'Essay' in 14:00–15:50? It's due Fri." **Plan it** puts it on your calendar (Undo for a few seconds), **Something else** picks another to-do or plain focus time, **Leave it open** says no. Deciding when and where you'll do something makes it much more likely to happen (implementation intentions; Gollwitzer, 1999), and planning an unfinished task also stops it nagging at you (Masicampo & Baumeister, 2011). That's the whole point of the card.
  - With no to-dos, on a steady or heavy day it offers the free stretch as focus time instead.
- **To-dos.** The things you need to do that aren't on the calendar. Each one gets a name, how hard (easy, medium, hard), how big (under 1h, 1–2h, half a day) and an optional due date. Runa takes your word for how hard it is and never checks back.
- **How hard each event is, said once.** Next to each upcoming event: tap **how hard?** and pick easy, medium or hard. It counts that way straight away, for every event with that name.
- **One optional evening question:** "How heavy did today feel?" (1–5 or Skip). It's the only thing asked after the fact, because it's how the light/steady/heavy thresholds tune to you.
- **The day line.** Today as one line, drawn like handwriting, from your day start to your day end. Each event is a loop at its real time: wider for longer, taller for harder, breathing slowly. Free time is the line running flat. Behind you it's solid, ahead it's faint, and a small salmon bead marks now; the event happening now is the salmon loop. Touch and hold, then slide, to read it ("Lab · 1–3 PM", "Free · 3–7 PM"). Once your day is over, its loops gather into the fan from the icon: the shape of a finished day. Time runs along a straight line, not round a circle, because position along a common scale is the most accurately read encoding (Cleveland & McGill, 1984). The only motion is the breathing, and with Reduce Motion on there's none. (`DayLine.swift`)
- **One evening notification** (optional) with tomorrow's summary.
- **Widgets** for the Home Screen and Lock Screen: today (or tomorrow, from the evening) and the week at a glance. One-time setup in Xcode, below.

The task timer and its Lock Screen Live Activity from earlier versions are gone: timing tasks felt like a chore, and Runa doesn't need it. Old timed tasks stay in the database (and the Mac export) untouched.

The first launch walks through setup: what Runa reads, which calendars count, your usual waking hours, and the evening notification. Change any of it later in **Settings** (the gear on the iPhone home screen; Settings or ⌘, in the Mac panel), which also has the accent colour and a "How Runa works" page.

## On-device intelligence

On iPhones and Macs with Apple Intelligence (iOS 26 / macOS 26), Runa uses Apple's on-device model (Foundation Models) for three narrow jobs. Nothing leaves the device, nothing is trained, and there's no chat. The rules stay in charge of every number. Switch it off in Settings; without it (older phones, Apple Intelligence off, model still downloading) every job falls back to the rules.

1. **Reading event titles.** "Session with Maya" or "PSET 4": a personal appointment? a deadline? The word lists miss titles like these. The model can only *add* to what the lists catch, so it can make Runa more private, never less. Each title is read once and remembered on the device. (`App/Intelligence.swift`)
2. **Reading a quick-add line.** "econ essay, couple hours, by friday" → name, size, due date, which you confirm as chips. Rules read the line first (`QuickAdd.swift`); the model only fills what they missed. It never fills difficulty: if you didn't say how hard, Runa asks, because a suggested answer anchors people toward it. Dictation from the keyboard's mic works too.
3. **Wording the day.** One sentence under the card's headline (marked ✦), written only from the facts the rules worked out. Before it's shown, `BriefCheck` throws it away unless every time, duration and quoted name in it appears in those facts, and it says nothing about health, feelings, rest or stress. Language models can state things confidently that aren't true; this check is how Runa keeps the sentence honest (and keeps trust where it belongs; Lee & See, 2004).

**Without Apple Intelligence** (older iPhones, or switched off), Runa runs on its own rules, and nothing that matters changes: the load maths, insights, day line, to-dos and suggested times are all rules on every phone. What the model adds is reading looser wording. Most of that gap is closed without it:

- To-do lines understand "end of the week", "next Friday", "this weekend", "in two weeks", "the day after tomorrow", "tomorrow morning", "a couple hours", "half an hour", "all afternoon", plus anything Apple's built-in date reader finds ("Dec 18", "the 21st"; `NSDataDetector`, the one that underlines dates in Messages). On every device, no model.
- Any event can be marked by hand: long-press → **Mark private**, **Not private**, **Mark as a deadline**, **Not a deadline**. It applies to every event with that name, beats both the word lists and the model, and isn't shown with ✦ (it's your call, not the model's).

No cloud model as a fallback: "nothing leaves your phone" is worth more than a slightly better reading of "Session w/ Maya".

**Why not more?** An insight has to be true, and a model can invent a meeting. So the model reads and words; it never decides how heavy a day is or what you should do.

**You can always see where it was used.** Everything the model wrote or decided carries one mark, **✦**, and nothing else does: the card's sentence, a to-do whose day or size it read, an event it read as private or as a deadline. Tap the mark and Runa says what the model did there and what it was checked against; on an event, the same popover has **Not private** / **Not a deadline**. **Insights → On-device model** lists its jobs, whether it's on, and every title it flagged, each with **Wrong**. People should be able to see what an AI system did and why (Amershi et al., 2019, guidelines 1, 2 and 11). And because showing every model call also shows its mistakes, and people abandon a system quickly after seeing it err (Dietvorst, Simmons & Massey, 2015), fixing a mistake is always one tap. A correction is final: that title is never re-read.

## How Runa works out a day's load

1. **Time required ÷ time available.** Booked time inside your waking hours plus your to-dos' share of the day (below), divided by your waking hours, with overlapping events merged so nothing counts twice. This is the time-pressure view of workload from human factors (Hendy, Liao & Milgram, 1997). Applying it to a calendar day is our adaptation; the original model was built for operators such as air traffic controllers.
2. **A small cost for switching.** +0.03 for each pair of back-to-back events (up to 5) and +0.02 for each free gap under 30 minutes (up to 5). Interruptions and task switching carry a real cost (Mark, Gudith & Klocke, 2008; Monsell, 2003). **The weights are ours, not from those papers**, which is why Runa tunes the thresholds per person (below).
3. **Deadlines** ("due", "exam", "submit"…) raise the level one step.
4. **Levels.** Light below 0.40, steady from 0.40, heavy from 0.65 until Runa has learned your own thresholds. These starting values are our design choice.

## To-dos

The calendar shows half your load: meetings and classes, not the report that has to fit between them. To-dos are the other half.

**Adding one is one line, and one tap.** On iPhone the input sits at the bottom of the screen, above the keyboard, so what you type and what Runa understood stay visible. Type "essay due fri" and Runa shows the name, day and size as it reads them; tap **easy**, **medium** or **hard** and it's added. If you said how hard ("…, hard"), Return adds it. The field stays open for the next one. Every add can be undone for a few seconds, instead of a confirm step on each one: making mistakes cheap to undo is less friction than asking first (Norman, 2013). Tap a to-do to change it; long-press for Plan it and Delete. On the Mac the field sits in the list as before.

**Or say a list.** Tap the mic and talk: "essay due friday, it's hard. groceries tomorrow, easy. then call the bank." Listening stops when you pause. Runa splits what you said into to-dos (at sentence ends, commas, and "then" / "also" / "after that"; a piece that is only details, like "it's hard", stays with the to-do before it), drops spoken lead-ins like "I need to", and shows them as a list. You tap how hard each one is, then **Add**. Speech is recognised **on the phone only** (`requiresOnDeviceRecognition`): if the phone can't do that for your language, the mic says so instead of sending your voice to a server. A typed line is never split, so "read chapter then summarise" stays one to-do.

**Then pick a slot.** Right after a spoken list is added, each to-do shows up to three free stretches before it's due (any day this week if it has no date), on different days where possible: "Today 2 PM", "Wed 9:30 AM", "Thu 4 PM". Tap one and it goes on your calendar as "Focus · name"; **Undo** takes it off, and **Undo all** takes back the whole list. A slot picked for one to-do isn't offered to the next. Nothing is placed unless you tap. The on-device model only helps read what you said; finding the slots is plain code (`Insights.slots`), because fitting things around a calendar is arithmetic, which a language model can get confidently wrong.

The list is grouped into **Due soon** (overdue, today, tomorrow), **This week** and **Later**. Each row shows a small weight mark (three bars, filled to how hard), the size, the due day, and its time: "● Tue 14:00" once it's on your calendar, or "fits Tue 14:00" where Runa found room (long-press → Plan it). Finished ones fold into "2 done today".

- **You say how hard; Runa believes you.** Easy counts 0.7×, medium 1×, hard 1.3× (the same range as event difficulty). People are good judges of how demanding their own work is, so there's no check-back afterwards.
- **Size is a bucket, padded.** People reliably underestimate how long their own work will take: the planning fallacy (Buehler, Griffin & Ross, 1994). So Runa asks for a rough size instead of minutes (30 min, 90 min, 4 h) and adds 25%. **The 25% is our choice**, not a number from the paper.
- **Spread over the days before it's due.** A to-do due Friday adds its weighted time evenly to each day from today to Thursday (all of it to today if it's due today or overdue). Undated to-dos stay on the list but count toward no day. Even spreading is a simplification: Runa doesn't know when you'll do it, only that it has to happen somewhere in those days.
- **Two insights come from to-dos:** "Not enough free time for what's due Friday" (the to-dos due by then need more time than the free stretches of 30 minutes or more before it), and "When to do 'Essay'", with up to three free stretches that fit before it's due, on different days where possible ("Tue 14:00", "Wed 09:30"). Tap one and it's added to your calendar as "Focus · Essay", with **Undo** for a few seconds. Once it's blocked, the suggestion goes away. Runa does the legwork; the choice stays yours. That's a deliberate level of automation: Runa suggests and you approve, rather than acting on its own (Parasuraman, Sheridan & Wickens, 2000).

Schoolwork such as an essay is load Runa plans around. Runa never helps write it.

## Insights and the evening summary

Runa compares the next 7 days with your own last 28 days of calendar, so it has a baseline from the first day without you logging anything. It looks for:

- **A heavier or lighter week than usual** (1.25× your usual booked hours, or 0.7×). For someone in sales with a packed week: "A heavier week than usual. 31h booked over the next 7 days. Your usual is about 22h."
- **Your to-dos**: not enough time before they're due, or when to do them (see To-dos).
- **Deadlines** on the calendar, with or without a free hour before them, and the best free block to use.
- **Heavy streaks**: three or more heavy days in a row, and the next light day to recover on. Load needs recovery time between demands, not just less of it (Meijman & Mulder, 1998).
- **No break**: three hours or more of events with gaps of 10 minutes or less.
- **No focus time**: no free hour in the next three days.
- **Short nights**: a late last event followed by an early first one.
- **The busiest day**: six or more events.

**The thresholds (1.25×, three hours, ten minutes and so on) are our own choices**, not values from the papers. They are a starting point to check with testers.

Beyond the next 7 days, the Insights screen also has:

- **Coming up:** the first of the two weeks after this one that's at least 1.3× your usual and 4 hours over it, or has 3 or more to-dos due. It lists what's due with the first free time this week to start on each, one tap to plan. A crunch is easiest to soften while it's still two weeks away.
- **Tap a day** in the week bars to see that day's line and every free half hour or more in it, and put an open to-do there (Undo for a few seconds).
- **Last 4 weeks:** to-dos you gave a time to against those you didn't, and how many of each got done. Only to-dos that are done or past due count. This is your own check of implementation intentions (Gollwitzer, 1999): does deciding when make you more likely to do it?

The same thresholds caveat applies: 1.3×, 4 hours and 3 to-dos are ours.

You can turn any of these off in Settings. Insights live on their own screen (INSIGHTS at the top of Today), and the top two also appear under the day card.

The evening notification carries tomorrow's summary instead of "your card is ready": the level, plus the most important thing about tomorrow. On the first evening of your week it also says how the week compares with your usual. The notifications are planned ahead from the calendar and replanned when the calendar changes, while Runa is open and, through background refresh, now and then while it's closed (iOS decides when). Nothing leaves the device to write them; it's all rules, no language model.

The **morning note** (off by default, in Settings → Notifications) comes at your day-start hour, only on days something is due or planned: "Due today: Essay. Free 2–4 PM. First up 9 AM." One a day at most, never repeated or escalated: each interruption costs attention (Adamczyk & Bailey, 2004).

## How Runa learns from you

Everything is kept in your own iCloud and recomputed on the device. No model is trained anywhere.

- **Your thresholds.** Each rated evening pairs the day's calendar score with how heavy it felt. Runa fits a straight line through those pairs and moves the light/steady/heavy cut-offs to where your days actually change. It only does this if busier days really did feel heavier. With few ratings the general thresholds still dominate (they count as 7 days), so one odd day can't swing them. The rating is a single 1–5 item, in the style of single-item mental effort ratings (Paas, 1992).
- **Event difficulty is what you say, not learned.** Say "Stats lab" is hard and every Stats lab counts 1.3× of its time from then on; easy counts 0.7×. The last thing you said wins, and **Clear** puts it back to normal. No averaging or waiting: it's your life, you know. (Earlier versions asked after each event and averaged the answers; that's gone.)
- **Your answers to the card** (Block it, Not now, Useful, Not useful) are saved too, to judge which suggestions help.

The card always says what its level is based on ("Using general thresholds…" or "Tuned to you from 12 days you've rated"), so you can trust it as much as it deserves (Lee & See, 2004).

## Private appointments

Events that look like health or personal appointments (doctor, dentist, therapy, counseling, clinic…) **count as busy time**, because you can't be anywhere else then. But Runa **never names them, never asks you to rate them, and never learns from them**. The card just says "Includes 1 private appointment." Runa makes no medical claims of any kind. To leave a whole calendar out, untick it in Settings.

## iPhone and Mac

- **iPhone alone is the full app.** The Mac is optional.
- **Any calendar account works, not just Apple's.** Runa reads whatever the device's Calendar app has: iCloud, Outlook/Exchange, Google. To add a school Outlook calendar: iPhone Settings → Apps → Calendar → Calendar Accounts → Add Account → Microsoft Exchange (Mac: System Settings → Internet Accounts). If your school blocks that (some require the Outlook app), publish the calendar from Outlook on the web (Settings → Calendar → Shared calendars → Publish a calendar → ICS link) and add the link as a subscribed calendar. Subscribed calendars refresh more slowly, every few hours.
- **Each device reads its own calendar** through Apple's EventKit. Your calendar accounts (iCloud, Google, Outlook) already sync between your devices, so both see the same events. Runa never uploads your calendar.
- **What Runa syncs** through your own iCloud: your ratings, your card answers and any timed tasks. So what you rate on the phone tunes the Mac too.
- **Turn the evening notification on for one device only**, usually the iPhone.
- **The Mac** lives in the menu bar for a glance at the card, and can export timed tasks to a folder (below).

## Your data

- **Everything Runa stores lives in your own iCloud** (SwiftData with CloudKit). Nobody else can read it, including the developer.
- **The Mac exports** timed tasks as `tasks.csv` and `Days/YYYY-MM-DD.md` to a folder you choose (default `~/Library/Application Support/Runa`, change it with **Change…**). Only the Mac writes files.

CSV columns: `id, date, start_hour, category, name, estimate_min, difficulty_before, start, end, actual_min, difficulty_after, difficulty_gap, time_ratio`.

## Day and night

Runa has two looks: **Night**, warm matte near-black with khaki text, and **Day**, sage with near-black text. Both keep one accent colour (salmon by default, or one of nine others, greens and blues included, in **Settings → Look**; all ten pass WCAG AA contrast), darker by day for contrast. By default Runa follows the phone or Mac (Settings → Display & Brightness); **Settings → Look** can pin it to Day or Night. The widgets follow the phone's appearance and your accent.

## Type

- **Inter** by Rasmus Andersson, for sentences. SIL Open Font License 1.1.
- **Martian Mono** by Evil Martians, for readings (times, counts, labels). SIL Open Font License 1.1.

Both are bundled in `Runa/Runa/Fonts` with their licences, converted from the published web files to TTF without changes, and scale with the system Text Size setting.

## Research credits

Runa builds on published research. Where a number in Runa is our own choice rather than from a study, the text above says so.

- Adamczyk, P. D., & Bailey, B. P. (2004). If not now, when? The effects of interruption at different moments within task execution. *CHI 2004*. (Why the nudge comes in the evening, at a natural break.)
- Amershi, S., et al. (2019). Guidelines for human-AI interaction. *CHI 2019*. (Make clear what the system can do, and how well.)
- Ancker, J. S., et al. (2017). Effects of workload, work complexity, and repeated alerts on alert fatigue in a clinical decision support system. *BMC Medical Informatics and Decision Making, 17*, 36. (Few notifications.)
- Buehler, R., Griffin, D., & Ross, M. (1994). Exploring the "planning fallacy": Why people underestimate their task completion times. *Journal of Personality and Social Psychology, 67*(3), 366–381. (The optional timer's starting assumption that tasks run long; 1.25× is our choice.)
- Deci, E. L., Koestner, R., & Ryan, R. M. (1999). A meta-analytic review of experiments examining the effects of extrinsic rewards on intrinsic motivation. *Psychological Bulletin, 125*(6), 627–668. (No streaks or rewards.)
- Hendy, K. C., Liao, J., & Milgram, P. (1997). Combining time and intensity effects in assessing operator information-processing load. *Human Factors, 39*(1), 30–47. (Load as time required ÷ time available.)
- Horvitz, E. (1999). Principles of mixed-initiative user interfaces. *CHI 1999*. (Suggest, let the person decide.)
- Carroll, J. M. (1990). *The Nurnberg Funnel: Designing Minimalist Instruction for Practical Computer Skill*. MIT Press. (Onboarding shows worked examples instead of describing the app.)
- Cleveland, W. S., & McGill, R. (1984). Graphical perception: Theory, experimentation, and application to the development of graphical methods. *Journal of the American Statistical Association, 79*(387), 531–554. (Why the day is a line, not a ring.)
- Dietvorst, B. J., Simmons, J. P., & Massey, C. (2015). Algorithm aversion: People erroneously avoid algorithms after seeing them err. *Journal of Experimental Psychology: General, 144*(1), 114–126. (Why every model call can be corrected in one tap.)
- Gollwitzer, P. M. (1999). Implementation intentions: Strong effects of simple plans. *American Psychologist, 54*(7), 493–503. (The card's plan: deciding when and where makes follow-through more likely.)
- Masicampo, E. J., & Baumeister, R. F. (2011). Consider it done! Plan making can eliminate the cognitive effects of unfulfilled goals. *Journal of Personality and Social Psychology, 101*(4), 667–683. (Planning an unfinished task stops it intruding.)
- Lee, J. D., & See, K. A. (2004). Trust in automation: Designing for appropriate reliance. *Human Factors, 46*(1), 50–80. (Showing what each level is based on.)
- Meijman, T. F., & Mulder, G. (1998). Psychological aspects of workload. In P. J. D. Drenth, H. Thierry & C. J. de Wolff (Eds.), *Handbook of Work and Organizational Psychology, Vol. 2* (pp. 5–33). Psychology Press. (Effort–recovery: heavy stretches need recovery time.)
- Mark, G., Gudith, D., & Klocke, U. (2008). The cost of interrupted work: More speed and stress. *CHI 2008*. (Switching cost.)
- Monsell, S. (2003). Task switching. *Trends in Cognitive Sciences, 7*(3), 134–140. (Switching cost.)
- Norman, D. A. (2013). *The Design of Everyday Things* (Revised ed.). Basic Books. (Undo instead of confirming: make errors cheap to reverse.)
- Paas, F. G. W. C. (1992). Training strategies for attaining transfer of problem-solving skill in statistics: A cognitive-load approach. *Journal of Educational Psychology, 84*(4), 429–434. (Single-item effort rating.)
- Parasuraman, R., Sheridan, T. B., & Wickens, C. D. (2000). A model for types and levels of human interaction with automation. *IEEE Transactions on Systems, Man, and Cybernetics, Part A, 30*(3), 286–297. (The trust ladder: Runa suggests, you approve.)
- Reeves, B., & Nass, C. (1996). *The Media Equation*. Cambridge University Press. (Why Runa doesn't talk like a person.)
- Weiser, M., & Brown, J. S. (1996). Designing calm technology. *PowerGrid Journal, 1*(1). (Calm, peripheral design.)

## Layout

```
App/                 the Mac + iPhone app (SwiftUI, SwiftData), compiled by the Xcode project
Sources/RunaCore/    shared logic, no UI: Forecast, LoadProfile, LoopField, TaskRecord, CSV, Calibration, DaySummary
Shared/              code in both the app and the Lock Screen widget
Widgets/             the Lock Screen and Dynamic Island timer (iPhone widget extension)
Tests/RunaCoreTests/ tests for RunaCore (swift test)
Runa/                the Xcode project (Mac + iPhone target)
```

## One-time Xcode setup

The Xcode project is already in `Runa/` (Xcode 27 format). It compiles `App/` and `Sources/RunaCore/` in place (no package link; `Package.swift` is only for `swift test`), so edits there are what the app runs. App Sandbox is off (it would block exporting to your vault), and background push is on for iPhone sync. The bundle ID is `com.runaOS.Runa`. Deployment targets are macOS 14 and iOS 17, matching `Package.swift`.

What's left needs your Apple account, so it happens in Xcode:

1. **Open** `Runa/Runa.xcodeproj`.
2. **Signing & Capabilities** (Runa target) → **+ Capability**:
   - **iCloud:** tick **CloudKit**. Under Containers click **+** and add `iCloud.com.runaOS.Runa`, then tick it. Container IDs are permanent, so check the spelling. Make sure the saved ID starts with `iCloud.`.
   - **Push Notifications** (and on the Mac, **Background Modes → Remote notifications** if Xcode offers it). This is how the other device hears about changes.
3. **Run on the Mac:** destination **My Mac**, ⌘R. Runa opens a window and shows the circled R in the menu bar.
4. **Run on the iPhone:** connect it by cable once and turn on Settings → Privacy & Security → **Developer Mode** (it restarts). Choose the iPhone as the destination, ⌘R. Both devices must use the same iCloud account.

The app icon (`Design/AppIcon/AppIcon.appiconset`) is already installed in `Runa/Runa/Assets.xcassets`.

Sync can take up to a minute the first time while iCloud sets up Runa's database.

### Before TestFlight

Run the app once from Xcode on a device signed into iCloud (that creates Runa's record types in CloudKit's development environment), then in the [CloudKit Console](https://icloud.developer.apple.com) choose the `iCloud.com.runaOS.Runa` container → **Deploy Schema Changes** to production. TestFlight builds use production; without this step, testers see "iCloud sync is off" and Runa works on one device only. Repeat whenever a new kind of record is added (v0.4 added `DayRating` and `EventRating`; **v0.5 adds `TodoEntry`**, so deploy again before the next TestFlight build or testers' to-dos won't sync).

### Updating to v0.3 (calendar card)

Pull the branch and press ⌘R on each device; Setup appears on first launch. The project already has the calendar permission text and, on the Mac, the Hardened Runtime calendar access, and new files in `App/` are picked up automatically.

### Widgets (one-time setup, iPhone)

Runa has a widget for the Home Screen (small: today; medium: today plus the week as seven bars) and the Lock Screen (one line, a two-line summary, or a ring of how full the day is). From your evening hour it shows tomorrow, like the card. The code is in `Widgets/` and `Shared/`; the extension target has to be made in Xcode:

Already set up: the `RunaWidgetsExtension` target (iOS 17+) builds `Widgets/` and `Shared/`, and the iPhone app and widget share the App Group `group.com.runaOS.Runa`. The widget is embedded only in the iPhone app. To try it: ⌘R on the iPhone, open Runa once (that writes the first summary), then long-press the Home Screen → Edit → Add Widget → Runa.

How it stays current: the widget does no maths and reads no calendar. Each time Runa works out your week, it saves a small summary for the widget and asks it to redraw. The widget also redraws on the hour (so "Free from" moves along), at midnight, and at your evening hour. If Runa hasn't been opened for 12 hours, the widget says how old its numbers are. Lines that can contain event or to-do names are marked privacy-sensitive, so iOS can hide them where it redacts widget data on a locked phone. Private appointments are never named anywhere, widgets included.

### If something goes wrong

- **"iCloud sync is off on this device"** appears in the app: the iCloud container from step 2 is missing or not ticked. Runa still works on that device alone.
- **Errors about "actor isolation" or "main actor":** the project sets **Default Actor Isolation** to `nonisolated`. Xcode 27's template default (`MainActor`) conflicts with SwiftData's iCloud sync.
- **The app freezes and Xcode highlights a line:** the debugger has paused it on an error. Copy the message, then stop with ⌘. (or quit Xcode if that doesn't work).
- **Calendar prompt never appears on the Mac:** System Settings → Privacy & Security → Calendars, turn Runa on, then reopen Runa.
- **The menu bar icon doesn't appear:** it may be hidden behind the MacBook notch, or blocked in System Settings → Menu Bar.

## Changing what syncs (read before adding or changing a @Model)

Every synced type is listed in `RunaApp.syncedModels`. TestFlight builds use iCloud's **Production** schema, which only changes when you deploy, and fields there can never be removed or renamed. After adding a type or a field:

1. Add the type to `RunaApp.syncedModels`.
2. Run a debug build with the schema initializer on. On iPhone (cable connected): `xcrun devicectl device process launch --device <UDID> --terminate-existing --console com.runaOS.Runa -- -initializeCloudKitSchema YES`. It prints `Runa: CloudKit schema initialized`. (On the Mac: `defaults write com.runaOS.Runa initializeCloudKitSchema -bool YES`, then ⌘R. Mac uploads currently stall, so prefer the iPhone.)
3. CloudKit Console → Development → **Deploy Schema Changes…** → Deploy.

Skip step 3 and TestFlight builds silently stop syncing the new type.

## Tests

`swift test` from the repo root, or open `Package.swift` in Xcode and press ⌘U.
