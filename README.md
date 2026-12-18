# Runa

**Runa finds time for what you need to do, around what's already on your calendar.**

An iPhone and Mac app. It reads your calendar, shows you how full each day really is, and suggests when to do the things that aren't on the calendar yet. It only changes your calendar when you tap.

- **App Store name:** Runa: Day Planner
- **Subtitle:** Built on how attention works
- **Status:** in TestFlight testing

---

## What it does

### Today

- **The day in a sentence.** On iPhone, the title of the screen is the day itself: "Packed afternoon, open evening." Under it are the level (light, steady or heavy) and the hours behind it ("4h 20m booked + 10h to-dos"), then the way through ("First break 3 PM, 15 min."). When the day changes, the figures roll to their new values, like a reading updating. From your evening hour it describes tomorrow. Behind it is a soft light in your accent colour that follows the day. It's as big and as strong as the day is full, so when you tick a to-do off or move one to tomorrow, you see the day get lighter, along with the sentence (feedback; Norman, 2013). It also sits where now is in your day, moving from left to right between morning and evening. It moves only when one of those changes, never pulses or loops (an ambient display; Pousman & Stasko, 2006), and it turns off with Increase Contrast or Reduce Transparency.
- **Next step.** One suggestion, when there's something to decide: "Put “Groceries” in 5–5:45 PM?" **Plan it** puts it on your calendar, **Pick time** lets you choose the day, the minute and the length, and **Skip** leaves it. It comes first because deciding when you'll do something is what gets it done (Gollwitzer, 1999).
- **Your day, drawn.** From your day start to your day end, in the form you pick in setup or Settings:
  - **Arc** (the default): your waking day as an arch of ticks, with the open time left in the middle.
  - **Bar:** the day as a straight ruler that fills in as it goes.
  - **Ring:** all 24 hours as a dial, noon at the top.
  - **Line:** a loop for each event, wider for longer and taller for harder.

  In every form the past is darker, to-dos you've given a time are in your accent colour, and a dot marks now. A label says what's next ("Lab in 40 min", "Free until 3 PM"). Slide along the drawing to read any part of it ("Lab · 1–3 PM").
- **The day card.** The day's counts (events, open time, to-dos) and closer looks: **Open** (the free stretches), **To-dos** (what's open and how long it takes) and **Week**. **Breakdown ↗** opens the whole day. On the Mac the card also carries the day's sentence.
- **Still to come.** The next three events, each with how hard you've said it is. Tap for the whole day: every event, your focus blocks (mark the to-do **Done** or **Free up** the time) and the free time to plan into.
- **Hide what isn't yours.** Long-press an event → **Not relevant: hide it**, and Runa stops counting every event with that name (a holiday, someone else's flight on a shared calendar). It stays in your calendar. Bring it back in Settings → Hidden events.
- **Widgets** for the Home Screen and Lock Screen, in your look and accent. Small: the day on a ring with the free time left. Medium: the day as a bar with its hours. Large: adds the week as seven bars. The widget gets no event names, only times, whether an event is hard, and whether it's a to-do you planned. On a tinted or clear Home Screen its marks draw stronger, and your planned to-dos and now take the tint colour. The app icon has a tinted version too.

### To-dos

The calendar only shows half your load. To-dos are the other half: the essay, the taxes, the call you keep putting off.

- **One button to add.** The mic in the dock opens quick add, already listening. **Type** there switches to the keyboard. There used to be a + beside it that opened the same panel to type; two buttons for one panel was one too many. If Runa can't use the microphone, the panel opens with the text line.
- **To-do or event.** Something to do (Runa finds the time) isn't the same as somewhere to be (at a set time). As you type, Runa shows which it read, **To-do** or **Event**, and one tap switches it.
- **Type a to-do:** "essay due fri". Runa reads the name, the day and the size as you type, then you tap **easy**, **medium** or **hard**.
- **Or say a list.** Tap the mic and say several at once: "essay due friday, it's hard. groceries tomorrow. then call the bank." An orb in your accent colour moves with your voice, and each to-do Runa hears appears around it, so you can see what it caught while you talk (visibility of system status; Nielsen, 1994). When you stop, Runa splits what you said into separate to-dos for you to check. Speech is recognised on the device, and Runa learns your own words (to-do names and event titles).
- **A time makes it an event.** "dentist thu 3pm" reads as an **Event**: **Add to calendar** opens Apple's own new-event sheet, filled in, to check and save there. A time on a deadline ("essay due fri 5pm") stays a to-do. (iPhone only for now.)
- **A list in one line.** Pasted, or said into the keyboard's mic: "Laundry tonight. Call the bank tomorrow. Dentist Thursday at 3 PM." Runa offers to **Split** it, so each is its own to-do or event. An event from a list goes straight onto your calendar at the time shown in its row, and Undo takes it off.
- **Then decide where it fits.** Right after you add a to-do, Runa offers up to three free times before it's due, and **Pick a time…** for your own. A hard to-do gets the roomiest free stretch that day; an easy one the shortest gap it fits in, saving long stretches for harder work. Tap one and it goes on your calendar as "Focus · Essay", or decide later. If the day changes, tap the to-do → **Move it to a time I pick…**, or long-press → **Push to…** a later free time. Hold a to-do (or use **•••** in Week) to delete it, send it, or take its block off your calendar. A one-time hint points each of these out the first time it's useful, instead of a tour up front (Carroll, 1990).
- **Tightest first.** To-dos are listed by how little free time is left before each is due, worked out from your calendar (least slack first). Each row reads date, name, a thin line, and the circle to tick it off at the right edge, within reach of your thumb (Hoober, 2013). Ticking one off runs the line from the name into the circle, and the circle fills as it arrives: the loop closes, which is what finishing does (Masicampo & Baumeister, 2011). With Reduce Motion it just fills. Only the most pressing date is outlined. A date that went by says **Was due Tue**, and **New date** gives Today, Tomorrow, In a week, Pick a day or No date. Runa doesn't label rows "Tight" or "Overdue": when every row is flagged, none of them stands out (Ancker et al., 2017), urgency labels pull people toward whatever is marked over what matters (Zhu, Yang & Hsee, 2018), and a list of verdicts is a reason to avoid opening the app (Sirois & Pychyl, 2013).
- **Everything can be undone** for a few seconds: adding, deleting, ticking off, and placing on the calendar.
- **Finishing one closes what was about it.** Tick off "econ essay" and a calendar deadline like "Econ essay due" stops being flagged, its focus block stops counting as a plan, and "what's next" stops counting down to it. If the block is still ahead, Runa offers **Free up Thu 14:00** to take it off your calendar, with Undo.

### Week

Your next seven days, forecast first. On iPhone the title is the week as a sentence, as on Today: "Heavy days: today and Friday.", with the hours booked, the busiest day and, once there's history, how it compares with your usual week under it.

- **Days.** Each day is a line on one clock, its events as bars, with the hours booked and the level at the end, so a packed Thursday and an open Saturday stand out before any detail: overview first, details on demand (Shneiderman, 1996), with every day on one scale so they compare by position (Cleveland & McGill, 1984). Tap a day to see it hour by hour, with a free time to tap for the to-do you picked. Drag your own focus blocks to a new time and Runa says what the new time runs into; your meetings stay where they are. The Mac shows the same seven lines.
- **To-dos.** Grouped by when they're due (Today, This week, Later), each with a suggested time to take, or **Pick…** for your own.
- **Runway.** With two or more open to-dos, **Build my runway** lays them across the next 7 days as a draft: "5 to-dos over 4 days. The hard ones are on Thu and Sat, lighter days." The draft shows dashed on the days. Take any off with ×, and **Add all** puts the rest on your calendar, with Undo. It's a draft because Runa suggests and you decide (Parasuraman, Sheridan & Wickens, 2000).
  The rules: due soonest first, never on or after the due day, hard work on the lighter days, not two hard things on one day when there's another choice, heavy days last, more than 3 on a day only to make a due date, and to-dos with no date fill a day at most halfway. Rules place things, not the language model: placing several things under several constraints is where language models do worst (Xie et al., 2024).
- **Coming up:** a heavy week one or two weeks out, while there's still time to start early, with one tap to plan each thing that's due.
- **Worth knowing:** Runa compares the coming week with your last four weeks, so it's useful from the first day without you logging anything. It points out a heavier or lighter week than usual, not enough free time before something's due, deadlines, long stretches with no break (Mark, Gudith & Klocke, 2008), several heavy days in a row (recovery between them matters; Meijman & Mulder, 1998), no free hour for focus, and short nights.
  - **Every row can be answered:** pick a time, **Got it**, or **Done** for a deadline you've handled. It goes at once, with Undo, and doesn't come back while it's about the same thing. Say Got it to the same kind three times in two weeks and Runa asks whether to stop showing it.
  - **It follows your calendar.** An event added in the Calendar app, or a sync from another device, shows up straight away.
- **Looking back,** on Sundays (behind a button the rest of the week): of the to-dos you gave a time to, and the ones you didn't, how many got done; and which kinds of events you've said are hard.

### Tonight and Your week

The daily and weekly summaries. Runa drafts both from your calendar and to-dos; there's nothing to write or rate, and nothing is scored.

- **Tonight**, on Home from your evening hour: the to-dos still open from today, with **Move to tomorrow** (one tap, undoable) for the ones that were due, and **Find new times** for ones whose planned time ended. What you finished sits in one quiet line. Planning an unfinished task is what stops it nagging at you (Masicampo & Baumeister, 2011).
- **Your week**, on Home on the day your week starts: the next 7 days first (hours booked, the busiest day, how it compares with your usual week once there's history), what's due first, then one line looking back. **Plan the week** opens Week.

Settings → Home → Choose sections can switch them off.

### Notifications (optional)

- **Evening summary:** tomorrow in a line, at your evening hour, with **Plan it** when Runa has a time for a to-do.
- **Morning note:** only on days something is due or planned. "Due today: Essay. “Essay” is planned for 2:00 PM."
- **Before a planned block:** off, or 5 to 30 minutes before each focus block, with **Done** to tick it off from the notification.

Each one is optional, none repeats or escalates, and Runa clears its own out-of-date ones, because every extra interruption costs attention (Adamczyk & Bailey, 2004). None names an event from your calendar.

### Settings

The gear on Today (or **Settings**, ⌘, on the Mac): the look, the accent colour, how the day is drawn, Day or Night, which calendars count, your usual hours, notifications, what Runa watches for, and on-device intelligence.

**Home** sets how much Today shows: **Simple** (what to do next, your day drawn, your to-dos, and what's still open tonight), **Standard** (everything, kept light) or **Full** (everything, plus to-do and event difficulty in words, and how the levels are tuned). **Choose sections** switches each part on or off. People do better with an interface they shape than one that rearranges itself (Findlater & McGrenere, 2004), so Home never hides a section on its own.

### Looks

Seven looks, picked in setup by seeing them (the screen changes as you tap) and changeable in Settings. Each sets the palette, type weight, line weight and surface together. The accent colour, Day or Night, and how the day is drawn work with any of them.

- **Soft:** warm off-white or near-black, pastel accents.
- **Graphite:** neutral, signal orange, bolder type and a heavier line.
- **Steel:** blue-grey or blue-black, cobalt.
- **Volt:** white or black, acid green (a deep olive by day, where acid green is too light to read).
- **Carbon:** aluminium or gunmetal, red. Red here only marks now and what you picked, never a warning.
- **Clay:** sand or dark clay, moss. Depth comes from lightness, not shadows.
- **Slate:** light grey or near-black, iris (violet). Runa starts in Slate with Iris, by day and at night. The one look with Liquid Glass on its floating controls (the dock, switchers and round buttons), with solid ones under Reduce Transparency or Increase Contrast.

In every look, one accent colour on a neutral screen marks only what's happening now and what you've picked, which is what lets it stand out at a glance (Treisman & Gelade, 1980). A look changes colour and weight, never the shape of your day: position is time in every look. Every look is tested against every accent, by day and by night, for readable contrast.

### Setup

About a minute, in six steps. Everything in it can be changed later in Settings.

- **Welcome.** It starts as the launch screen; the mark moves up into its tile, the one line of what Runa does comes into focus word by word, and under the button it says: "No account. Your calendar stays on your iPhone."
- **How it works.** A short example plays by itself: a sample day draws in, Runa says it in one sentence, and a to-do gets a time in the gap the sentence named. The three lines underneath light up as each part happens. People learn an app faster from a worked example than from a description of it (Carroll, 1990). The same example is in Settings → How Runa works.
- **Your look,** picked by seeing it.
- **Privacy.** Four promises arrive one at a time: your calendar is read on the device and sent nowhere; your to-dos and answers sync only through your own iCloud; the only AI is Apple's on-device model; and Runa never looks at email, your screen or other apps, with no account, ads or tracking. This step comes right before the calendar permission, so the reason comes before the system asks (Apple's Human Interface Guidelines on privacy). Each promise is true of the code.
- **Calendar.** Right after you connect, the first thing you see is your own day, said the way Today will say it.
- **Your waking hours** and **notifications.**

Every animation in setup has a Reduce Motion version that simply fades.

### The icon and the opening

The icon is the moon rising over your day: two ribbons follow the arc Runa draws your day on, the outer one your waking day and the inner one what's booked, and the moon rises from behind the outer one. It uses only Runa's own colours: an Iris dusk by default, and Slate's near-black at night with the moon and Iris ribbons lit against it, so the dark icon looks like the app after dark rather than the default dimmed. It shows what Runa does rather than spelling its name. It has default, dark and tinted versions, and the Mac gets its own rounded square.

The first time you open Runa, and when you come back after three hours or more, the icon shows for about a second and fades into Today; on the first open it then glides up into setup's welcome screen. Otherwise you go straight in: Runa is an app you glance at several times a day, and a pause every time would be a wait. With Reduce Motion on it only fades. The Mac has no opening.

**Switches.** Today and Week, Days and To-dos, the day card's views, one day's hours for another: the marker slides, the old content goes at once and the new one fades in, in under a fifth of a second. Animating the swap itself made the page jump (both views took up room while one faded out) and made one view's text morph into the other's. A quick fade-in for things that don't map onto each other is the "fade through" pattern in Google's Material motion guidance; iOS's own tab bars swap at once.

---

## How it's built, and why

Each choice below comes from research in human factors and HCI. Sources are at the end.

- **It suggests; you decide.** Runa finds the time, but nothing goes on your calendar until you tap (a chosen level of automation; Parasuraman, Sheridan & Wickens, 2000). A planner that moves your calendar by itself takes you out of the loop, and you stop knowing why your week looks the way it does (Endsley & Kiris, 1995).
- **Planning is the point.** Deciding *when* you'll do something makes you much more likely to do it (Gollwitzer, 1999), and planning an unfinished task stops it nagging at you (Masicampo & Baumeister, 2011).
- **Undo instead of "Are you sure?"** Making mistakes cheap to reverse costs less than confirming every action (Norman, 2013).
- **Your answers change what it says next.** An assistant should be easy to dismiss, remember what you just did, learn from it, and let you decide how it adapts (Amershi et al., 2019, guidelines 8, 12, 13 and 17). So every insight can be answered, finishing a to-do closes what was about it, and Runa asks before it stops showing a kind of insight.
- **Calm by default.** Few notifications, nothing flashing, no streaks, rewards or scores for your day (Weiser & Brown, 1996; Ancker et al., 2017; Deci, Koestner & Ryan, 1999).
- **It's yours.** People customise partly to express who they are, not only for control (Marathe & Sundar, 2011), so setup asks you to pick a look instead of handing you one.
- **You say how hard something is.** Runa never guesses it, and counts it the way you said.
- **Lines for comparing.** Position along a common scale is the most accurately read kind of chart (Cleveland & McGill, 1984), so Week puts its seven days on lines against one clock.
- **Show the week, not a score of it.** What helps you plan is seeing where your days are heading (situation awareness; Endsley, 1995), so Week shows the days themselves and lets you act on them.
- **Urgency is worked out, not asked.** A due date alone says little: Friday is relaxed on an empty week and tight on a packed one. Runa counts the free time before it instead (slack, as in least-slack-first scheduling).
- **Your calendar's own editor for new events.** A typed event opens Apple's event sheet, filled in, so you check and save it in the place you already trust, and a misread time is caught there.
- **It says what it's based on.** With **Full** on, the day card says whether its levels are general or tuned to you, so you can trust it as much as it deserves (Lee & See, 2004).

### On-device intelligence

On iPhones and Macs with Apple Intelligence, Apple's on-device model helps with three small jobs:

1. **Reading event titles.** Is "Session with Maya" a private appointment? Is "PSET 4" a deadline? Is "Sertraline 8am" a reminder to take medicine?
2. **Reading a to-do line** the rules missed: "econ essay, couple hours, by friday".
3. **Wording the day** in one sentence.

The rules decide everything else: every number, every insight, every suggested time. The model only reads and words. Its sentence is checked before it's shown and thrown away if it mentions a time, name or length that isn't in the facts, or if its times don't add up.

- **You can always see where it was used.** Anything the model did is marked **✦**. Tap the mark to see what it did, and fix it in one tap if it's wrong (Amershi et al., 2019; Dietvorst, Simmons & Massey, 2015).
- **Nothing leaves the device.** There's no cloud model, even as a fallback.
- **Without Apple Intelligence** (older iPhones, or switched off), Runa runs on its rules and works the same. It still understands phrases like "end of the week", "in two weeks" and "a couple hours". You can mark any event private or as a deadline yourself (long-press it).

### Private appointments

Events that look like health or personal appointments (doctor, dentist, therapy…) **count as busy time**, because you can't be anywhere else then. But Runa **never names them, never asks about them, and never learns from them**. Runa makes no medical claims.

**Medicine.** A reminder to take medicine ("Meds", "Take pills", "Insulin", or a drug's name when the on-device model reads it) is private in the same way, and it **takes no time**: a calendar makes new events an hour long by default, and a pill would otherwise cost an hour of free time every day. It's listed as "Private", never drawn on the day, never moved or planned around, and Runa never reminds you to take it or asks whether you did. Only events up to an hour count as medicine, so a class or a shift with one of those words still takes its time. Long-press → **Not private** if Runa got it wrong.

**No calendar events named on the lock screen.** Notifications show where other people can see them, and no word list catches every private title, so the evening summary says when tomorrow starts, not with what ("Starts 9 AM"), and "Something's due tomorrow" rather than the deadline's name. To-dos you typed into Runa can be named. The app itself still names everything.

---

## The rules

### A day's load

1. **Time needed ÷ time available.** Booked time plus your to-dos' share of the day, divided by your waking hours. This is the time-pressure model of workload (Hendy, Liao & Milgram, 1997), adapted to a calendar day.
2. **A small cost for switching** between back-to-back events and for short gaps (Mark, Gudith & Klocke, 2008; Monsell, 2003).
3. **Deadlines** raise the day one level.
4. The result is **light**, **steady** or **heavy**.

### To-dos

- **How hard:** easy counts 0.7× its time, medium 1×, hard 1.3×. Events you mark as hard count the same way.
- **How long:** you pick a rough size (under 1h, 1–2h, half a day), and Runa adds 25%, because people underestimate how long their own work takes (Buehler, Griffin & Ross, 1994).
- **Spread over the days before it's due.** A to-do due Friday adds a share of its time to each day until then.

### How Runa learns

In the evening Runa may ask "How heavy did today feel?" (1–5, or skip). Each answer pairs what the calendar said about the day with how it felt. Over time Runa moves the light / steady / heavy cut-offs to where your days actually change, but only if busier days really did feel heavier (Paas, 1992).

**Looking back** also checks Runa's own plans: how many planned blocks ended with the to-do done that day, which part of the day your planned work tends to get done in, and how often light / steady / heavy matched how a day felt. Each line appears only once there's enough behind it. Once at least 6 blocks have been judged, Runway leans toward the parts of the day where your planned work gets done. Judging from your own record of similar work is the standard fix for over-optimistic plans (Kahneman & Tversky, 1979).

Everything is worked out on your devices. Nothing is sent anywhere, and no model is trained.

### When Runa asks

Runa asks one other question, and only when the answer matters: how hard a kind of event is. For each event this week you haven't rated, Runa works out what easy, medium and hard would each make of the days it's on. If no answer would move a day between light, steady and heavy, Runa doesn't ask. When one would, Worth knowing asks about the event that changes the most days: "How hard is “Work shift”? Your answer decides whether tomorrow reads steady or heavy." The answer counts at once for every event with that name, with Undo. Runa asks once a day at most, "Not now" puts that event off for two weeks, and private events are never asked about.

An answer is worth what it changes about a decision (value of information; Howard, 1966), and asking has a cost of its own (Horvitz, 1999), hence once a day and "Not now".

### Starting values

These are set by hand, not taken from research. Testing is what checks them.

| What | Value |
|---|---|
| Light / steady / heavy | below 0.40 / from 0.40 / from 0.65 (until tuned to you) |
| Switching cost | +0.03 per back-to-back pair, +0.02 per gap under 30 min (5 each at most) |
| To-do padding | +25% |
| Heavier / lighter week | 1.25× / 0.7× your usual week, for the part of the week still ahead. Your usual is the middle of your last 4 weeks, and only once 3 of them had 2 h or more booked. Lighter also needs days 4–7 to hold at least a third of what they usually do (an empty end of the week is usually unplanned, not free) |
| Coming up | 1.3× your usual and 4 h over it, or 3+ things due |
| No break | 3 h of two or more events with gaps of 10 min or less (one long event isn't "no break") |
| Packed / busy / light part of the day | 70% / 40% / 10% booked |
| Not enough time before it's due | free time before it's due < 2× the time it needs |
| Where a to-do goes in a day | hard: the roomiest free stretch; easy: the shortest gap it fits; medium: the first |
| "at 7" with no am/pm | 7–11 morning, 12–6 afternoon |
| New event length | 1 hour, or the size you said (2 hours at most) |
| Focus block length | the to-do's padded time, up to the next quarter hour (2 h at most at a time) |

---

## Your data

- **Your calendar is read on each device** through Apple's EventKit and never uploaded. Any account the Calendar app has works: iCloud, Google, Outlook.
- **Runa writes to your calendar only when you tap:** a "Focus · …" block when you plan a to-do (undoable), an event you save yourself in Apple's event sheet, or an event from a list you add (its time is shown before you add, and Undo takes it off).
- **What Runa stores** (to-dos, ratings, your answers) lives in **your own iCloud** and syncs between your devices. Nobody else can read it, including the developer. Settings that are about you (your usual hours, hidden events, what Runa watches for, answered Worth knowing rows) sync the same way. Calendars you've turned off, notifications and looks stay on each device.
- **The Mac** can also export old timed tasks to a folder you choose, as `tasks.csv` and one Markdown file per day.

**Adding a school Outlook calendar:** iPhone Settings → Apps → Calendar → Calendar Accounts → Add Account → Microsoft Exchange (on the Mac: System Settings → Internet Accounts). If your school blocks that, publish the calendar from Outlook on the web as an ICS link and add it as a subscribed calendar. Subscribed calendars refresh every few hours.

---

## For developers

### Layout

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

### First-time setup

Open `Runa/Runa.xcodeproj`. Everything is configured except what needs your Apple account:

1. **Signing & Capabilities → iCloud:** tick **CloudKit** and the container `iCloud.com.runaOS.Runa`, and **Key-value storage** (the entitlements already ask for it; tick it if Xcode shows a signing error).
2. **Push Notifications** (and on the Mac, **Background Modes → Remote notifications**), so each device hears about changes from the other.
3. Check **Background Modes → Background fetch** is ticked on iPhone. That's what keeps notifications current while Runa is closed.
4. Run on the Mac (**My Mac**, ⌘R) or on an iPhone (turn on Developer Mode first). Both devices need the same iCloud account.

The widget target and the App Group `group.com.runaOS.Runa` are already set up. To try a widget, open Runa once, then add it from the Home Screen.

**Testing background refresh:** run on the iPhone from Xcode, put Runa in the background, then choose **Debug → Simulate Background Fetch**.

### Before each TestFlight build

TestFlight uses iCloud's **production** database, which only changes when you deploy. After adding or changing anything that syncs (a `@Model`):

1. Add the type to `RunaApp.syncedModels`.
2. Run a debug build with the schema initializer on. On iPhone (cable connected): `xcrun devicectl device process launch --device <UDID> --terminate-existing --console com.runaOS.Runa -- -initializeCloudKitSchema YES`. It prints `Runa: CloudKit schema initialized`.
3. In the [CloudKit Console](https://icloud.developer.apple.com): Development → **Deploy Schema Changes**.

Skip this and testers' new data silently won't sync. Fields in production can never be removed or renamed.

### If something goes wrong

- **"iCloud sync is off on this device":** the iCloud container isn't ticked. Runa still works on that device alone.
- **Errors about "main actor" or "actor isolation":** keep **Default Actor Isolation** set to `nonisolated`. The newer `MainActor` default conflicts with SwiftData's iCloud sync.
- **No calendar prompt on the Mac:** System Settings → Privacy & Security → Calendars, turn Runa on, reopen Runa.
- **No menu bar icon:** it may be hidden behind the notch, or blocked in System Settings → Menu Bar.

### Tests

`swift test` from the repo root, or open `Package.swift` in Xcode and press ⌘U.

---

## Credits

### Research

- Adamczyk, P. D., & Bailey, B. P. (2004). If not now, when? The effects of interruption at different moments within task execution. *CHI 2004*.
- Amershi, S., et al. (2019). Guidelines for human-AI interaction. *CHI 2019*.
- Ancker, J. S., et al. (2017). Effects of workload, work complexity, and repeated alerts on alert fatigue in a clinical decision support system. *BMC Medical Informatics and Decision Making, 17*, 36.
- Buehler, R., Griffin, D., & Ross, M. (1994). Exploring the "planning fallacy": Why people underestimate their task completion times. *Journal of Personality and Social Psychology, 67*(3), 366–381.
- Apple. (n.d.). *Human Interface Guidelines: Privacy*. https://developer.apple.com/design/human-interface-guidelines/privacy
- Carroll, J. M. (1990). *The Nurnberg Funnel: Designing Minimalist Instruction for Practical Computer Skill*. MIT Press.
- Cleveland, W. S., & McGill, R. (1984). Graphical perception: Theory, experimentation, and application to the development of graphical methods. *Journal of the American Statistical Association, 79*(387), 531–554.
- Deci, E. L., Koestner, R., & Ryan, R. M. (1999). A meta-analytic review of experiments examining the effects of extrinsic rewards on intrinsic motivation. *Psychological Bulletin, 125*(6), 627–668.
- Dietvorst, B. J., Simmons, J. P., & Massey, C. (2015). Algorithm aversion: People erroneously avoid algorithms after seeing them err. *Journal of Experimental Psychology: General, 144*(1), 114–126.
- Endsley, M. R. (1995). Toward a theory of situation awareness in dynamic systems. *Human Factors, 37*(1), 32–64.
- Endsley, M. R., & Kiris, E. O. (1995). The out-of-the-loop performance problem and level of control in automation. *Human Factors, 37*(2), 381–394.
- Findlater, L., & McGrenere, J. (2004). A comparison of static, adaptive, and adaptable menus. *CHI 2004*, 89–96.
- Gollwitzer, P. M. (1999). Implementation intentions: Strong effects of simple plans. *American Psychologist, 54*(7), 493–503.
- Hendy, K. C., Liao, J., & Milgram, P. (1997). Combining time and intensity effects in assessing operator information-processing load. *Human Factors, 39*(1), 30–47.
- Hoober, S. (2013). How do users really hold mobile devices? *UXmatters*, February 18, 2013.
- Horvitz, E. (1999). Principles of mixed-initiative user interfaces. *CHI 1999*.
- Howard, R. A. (1966). Information value theory. *IEEE Transactions on Systems Science and Cybernetics, 2*(1), 22–26.
- Kahneman, D., & Tversky, A. (1979). Intuitive prediction: Biases and corrective procedures. *TIMS Studies in Management Science, 12*, 313–327.
- Lee, J. D., & See, K. A. (2004). Trust in automation: Designing for appropriate reliance. *Human Factors, 46*(1), 50–80.
- Marathe, S., & Sundar, S. S. (2011). What drives customization? Control or identity? *CHI 2011*, 781–790.
- Mark, G., Gudith, D., & Klocke, U. (2008). The cost of interrupted work: More speed and stress. *CHI 2008*.
- Masicampo, E. J., & Baumeister, R. F. (2011). Consider it done! Plan making can eliminate the cognitive effects of unfulfilled goals. *Journal of Personality and Social Psychology, 101*(4), 667–683.
- Meijman, T. F., & Mulder, G. (1998). Psychological aspects of workload. In P. J. D. Drenth, H. Thierry & C. J. de Wolff (Eds.), *Handbook of Work and Organizational Psychology, Vol. 2* (pp. 5–33). Psychology Press.
- Monsell, S. (2003). Task switching. *Trends in Cognitive Sciences, 7*(3), 134–140.
- Nielsen, J. (1994). Heuristic evaluation. In J. Nielsen & R. L. Mack (Eds.), *Usability Inspection Methods* (pp. 25–62). Wiley.
- Norman, D. A. (2013). *The Design of Everyday Things* (Revised ed.). Basic Books.
- Paas, F. G. W. C. (1992). Training strategies for attaining transfer of problem-solving skill in statistics: A cognitive-load approach. *Journal of Educational Psychology, 84*(4), 429–434.
- Parasuraman, R., Sheridan, T. B., & Wickens, C. D. (2000). A model for types and levels of human interaction with automation. *IEEE Transactions on Systems, Man, and Cybernetics, Part A, 30*(3), 286–297.
- Pousman, Z., & Stasko, J. (2006). A taxonomy of ambient information systems: Four patterns of design. *Proceedings of AVI 2006*, 67–74.
- Shneiderman, B. (1996). The eyes have it: A task by data type taxonomy for information visualizations. *Proceedings of the 1996 IEEE Symposium on Visual Languages*, 336–343.
- Sirois, F., & Pychyl, T. (2013). Procrastination and the priority of short-term mood regulation: Consequences for future self. *Social and Personality Psychology Compass, 7*(2), 115–127.
- Treisman, A. M., & Gelade, G. (1980). A feature-integration theory of attention. *Cognitive Psychology, 12*(1), 97–136.
- Weiser, M., & Brown, J. S. (1996). Designing calm technology. *PowerGrid Journal, 1*(1).
- Xie, J., Zhang, K., Chen, J., Zhu, T., Lou, R., Tian, Y., Xiao, Y., & Su, Y. (2024). TravelPlanner: A benchmark for real-world planning with language agents. *ICML 2024*.
- Zhu, M., Yang, Y., & Hsee, C. K. (2018). The mere urgency effect. *Journal of Consumer Research, 45*(3), 673–690.

### Type

- **Inter** by Rasmus Andersson, for text.
- **Martian Mono** by Evil Martians, for times and numbers.

Both use the SIL Open Font License 1.1 and are bundled unchanged (converted to TTF) in `Runa/Runa/Fonts` with their licences.
