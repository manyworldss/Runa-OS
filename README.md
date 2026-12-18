# Runa

**Runa finds time for what you need to do, around what's already on your calendar.**

An iPhone and Mac app. It reads your calendar, shows you how full each day really is, and suggests when to do the things that aren't on the calendar yet. It only changes your calendar when you tap.

- **App Store name:** Runa: Day Planner
- **Subtitle:** Built on how attention works
- **Status:** in TestFlight testing

---

## What it does

### Your day at a glance

- **The day, said first.** On iPhone, Today opens on a sentence where other apps put the word "Today": "Packed until 5 PM, then free." The level and the numbers behind it sit right under it, the numbers set in the mono ("●●● Heavy · 8h 15m booked + 10h to-dos"), then the way through ("First break 3:30 PM, 15 min."). From your evening hour it says tomorrow. Behind it, a soft light in your accent is faint on a light day and fuller on a heavy one, so you get the gist before reading a word (an ambient display: Pousman & Stasko, 2006). It never says anything the sentence doesn't, and it's off with Increase Contrast or Reduce Transparency.
- **Your day, drawn.** Today across the top of the home screen inside an elevated instrument card, from your day start to your day end, in the form you pick in setup or Settings:
  - **Arc** (the default): a precision horizon arch of equal-length radial ticks across your waking day, with remaining open time and live status nestled inside, concentric dots on hard events, solid accent ticks on planned focus blocks, and a coaxial outward dot marking now.
  - **Bar:** a fine-ticked horizontal chrono-ruler that fills in as the day goes.
  - **Ring:** a 24-hour radial-tick chronograph dial with noon at the top and open time remaining in the middle.
  - **Line:** Runa's original breathing line, a loop for each event, wider for longer and taller for harder. When the day is over, the loops gather into Runa's fan mark.

  In every form what's behind you is darker, to-dos you've given a time are in your accent colour, and an accent dot marks now. A small label says what's next ("Lab in 40 min", "Free until 3 PM"), and it draws itself in once when you open the app (not again each time you come back to the home screen). Touch and slide along it (or around the ring) to read it ("Lab · 1–3 PM", "Free · 3–7 PM"). Week and the day sheet follow the form you picked; tomorrow's day card always shows the bar.
- **Hide what isn't yours.** Long-press an event → **Not relevant: hide it**, and Runa stops counting every event with that name (a holiday, someone else's flight on a shared calendar). It stays in your calendar. Bring it back in Settings → Hidden events.
- **The day card & Next step.** Today follows a calm 2-beat flow: an airy hero card (load level, one plain headline, dynamic lenses backed only by real data, and a live 3-column `EVENTS` / `OPEN` / `TO-DOS` metric strip, with the full fact breakdown tucked behind **Breakdown ↗**), followed by a dedicated **Next step** card right below it: "Put 'Essay' in 2–3:45 PM?" Tap **Plan it** to add it to your calendar, **Pick time** to choose your own day, exact minute and length, or **Skip** to leave it open.
- **Still to come.** The next three events, each with how hard you've said it is, as a card. Tap it, or **See the day**, for the day sheet: the day in a sentence, the day drawn, your focus blocks (mark the to-do **Done** or **Free up** the time), the free time to plan into, and every event. The card stays the same size on a full day.
- **Widgets** for the Home Screen and Lock Screen, showing today (or tomorrow, from the evening) the way the app draws it, in your look and accent: small is the day on a ring with the free time left in the middle; medium is the day as a bar with its hours and what's booked; large adds the week as seven bars. The widget gets no event names: each block is only a time, whether it's hard, and whether it's a to-do you planned. On a **tinted** or **clear** Home Screen, iOS keeps only how strong each mark is and paints it in one colour, so the widget draws its quiet marks stronger there, and your planned to-dos, now, the open time ahead and a heavy day take the tint colour. The app icon has its own tinted version.

### To-dos

The calendar only shows half your load. To-dos are the other half: the essay, the taxes, the call you keep putting off.

- **To-do or event.** Something to do (Runa finds the time) isn't the same as somewhere to be (at a set time). As you type at the bottom of the screen, Runa shows which it read, **To-do** or **Event**, and one tap switches it.
- **Type a to-do:** "essay due fri". Runa reads the name, the day and the size as you type, then you tap **easy**, **medium** or **hard**.
- **Or say a list.** Tap the mic: "essay due friday, it's hard. groceries tomorrow. then call the bank." While you talk, an orb in your accent colour swells and ripples with your voice (and breathes slowly when you pause). Each to-do Runa understands buds off the orb and settles as a bead on the ring around it, clockwise from the top, so you can see how many it has heard, not just that it's listening. When you stop, Runa splits what you said into separate to-dos for you to check. Speech is recognised on the phone only, and Runa learns your own words (to-do names and event titles) so they come out right.
- **A time makes it an event.** "dentist thu 3pm" or "call mom at 10:30" reads as an **Event**: **Add to calendar** opens Apple's own new-event sheet filled in, to check and save there. Switch it to **To-do** if it isn't. A time on a deadline ("essay due fri 5pm") stays a to-do. (iPhone only for now.)
- **A list in one line.** Said into the keyboard's mic (on phones where Runa's own mic can't listen on-device) or pasted: "Laundry tonight. Call the bank tomorrow. Dentist Thursday at 3 PM." Runa offers to **Split** it, and Return splits it, so each is its own to-do or event. In a list, an event goes straight onto your calendar at the time shown in its row, and Undo takes it off.
- **Then decide where it fits.** Right after you add a to-do, Runa offers up to three free times before it's due, and **Pick a time…** for your own, to the minute. A hard to-do gets the roomiest free stretch that day; an easy one the shortest gap it fits in, saving long stretches for harder work. Tap one and it goes on your calendar as "Focus · Essay", or type the next to-do and decide later. Planned it and the day changed? Tap it → **Move it to a time I pick…**, or long-press → **Push to…** a later free time. Every list of to-dos can delete, send or take a to-do's block off your calendar: hold a to-do on Home, or use **•••** on Week's task list; hold one of Runa's blocks on the grid or in Coming up to mark it done or take it off. A one-time hint points each of these out the first time it's useful, and goes once you've used it.
- **Tightest first, one marked.** To-dos are listed by how little free time is left before each is due (worked out from your calendar, not asked). Only the most pressing one has its date outlined; every other date is plain text. Each row reads like a line in a timetable: the date first, the name, a hairline, and the circle to tick it off at the right edge, where your thumb is (Hoober, 2013). Dates say what happened, not a verdict: **Was due Tue** under the name, and **New date** in the date column, which gives Today, Tomorrow, In a week, Pick a day or No date. Runa no longer writes "Tight" or "Overdue": when every row is flagged none of them stands out (Ancker et al., 2017), urgency labels pull people to whatever is marked over what matters (Zhu, Yang & Hsee, 2018), and a list of verdicts is a reason not to open the app (Sirois & Pychyl, 2013).
- **Everything can be undone** for a few seconds: adding, deleting, ticking off, and placing on the calendar.
- **Finishing one closes what was about it.** Tick off "econ essay" and a calendar deadline like "Econ essay due" stops being flagged, its focus block stops counting as a plan (on the day line, on Week, and in the morning note), and "what's next" stops counting down to it. If that block is still ahead, the receipt offers **Free up Thu 14:00** to take it off your calendar, with Undo.

### Week

**Week** (reachable in the floating bottom dock alongside **Today**) is your next seven days, forecast first. It opens on **Days**: the seven days as lines on one clock, each day's events as bars along its line, with the hours booked and a level (light, steady, heavy) at the end of each, so a packed Thursday and an open Saturday read at a glance before any detail: overview first, details on demand (Shneiderman, 1996), with every day on one scale so they compare by position (Cleveland & McGill, 1984). Tap a day to open it hour by hour: the day at full width, events named and side by side where they overlap, a 7-day strip above to move between days, and you tap the time you want. Drag your own focus blocks to a new time and Runa says what the time runs into as you drag; your real meetings open the day rather than move. **To-dos** groups your to-dos by when they're due (Today, This week, Later), each with its time to take or pick. The Mac shows the same seven lines. **Looking back** (how planned to-dos went, what makes your days heavy) opens from a button on weekdays and shows by itself on Sundays.

- **Runway.** With two or more open to-dos, a card at the top offers **Build my runway**: Runa lays them across the next 7 days as a draft. One sentence sums it up ("5 to-dos over 4 days. The hard ones are on Thu and Sat, lighter days."), each to-do sits under its day with its time, and the same blocks show dashed on the day lines and the hour grid. Take any off with ×, then **Add all** puts the rest on your calendar as focus blocks, with Undo. The rules (`Runway`): due soonest first, never on or after the due day, hard work on the lighter days, not two hard things on one day when there's another choice, heavy days last, more than 3 on a day only to make a due date, and to-dos with no date fill a day at most halfway. A to-do whose block passed without being ticked off is marked "still open after yesterday's block". The rules place things, not the language model: placing several things under several constraints is where language models do worst (Xie et al., 2024).
- **Give a to-do a time.** Pick an open to-do (tightest first), then tap a day and a free time in it to fit it there, or take Runa's suggestion with one tap. To-dos lists each to-do's suggested time with **Plan it**, or **Pick…** for a time you pick, down to the minute. Undo for a few seconds after.
- **Tap an event** (or a day with nothing picked) to open the day and its free time in detail.
- **Coming up:** a heavy week one or two weeks out, while there's still time to start early, with one tap to plan each thing that's due.
- **Worth knowing:** Runa compares the coming week with your last four weeks, so it's useful from the first day without you logging anything. It points out a heavier or lighter week than usual, not enough free time before something's due, deadlines, long stretches with no break, several heavy days in a row, no free hour for focus, and short nights.
  - **Every row can be answered.** Pick a time (a deadline offers up to three, and blocking one quiets it), tap **Got it**, or **Done** for a deadline you've handled. It goes at once, with Undo, and doesn't come back while it's about the same thing. Say Got it to the same kind three times in two weeks and Runa asks whether to stop showing it; Settings can turn it back on.
  - **It follows the calendar as it changes.** An event added in the Calendar app, or a sync from another device, reaches Worth knowing and Week straight away.
- **Looking back,** on Sundays (folded away the rest of the week): of the to-dos you gave a time to, and the ones you didn't, how many got done; and which kinds of events you've said are hard.

### Tonight and Your week

The daily and weekly summaries. Runa drafts both; there's nothing to write or rate.

- **Tonight**, on Home from your evening hour: the to-dos still open from today, with **Move to tomorrow** (one tap, undoable) for the ones that were due, and **Find new times** for ones whose planned time ended. What you ticked off sits in one quiet line. It closes loops rather than grading the day: planning an unfinished task is what stops it nagging (Masicampo & Baumeister, 2011), and Runa doesn't score days. If the day card is switched off, Tonight also says what tomorrow holds, in times and hours only ("Tomorrow looks heavy: 6.5h booked, from 9 AM.").
- **Your week**, on Home on the day your week starts: the next 7 days first (hours booked, the busiest day, and how it compares with your usual week once there's history), what's due first, then one line looking back (to-dos done, and how many planned blocks ended with the to-do done). **Plan the week** opens Week, where Runway can lay things out.
- **Plain names.** They're named for when they show, not as a ritual to perform ("shutdown", "weekly review"). Settings → Home → Choose sections can switch them off.

### Notifications (optional)

- **Evening summary:** tomorrow in a line, at your evening hour. When Runa has a time for a to-do it says so ("Runa suggests “essay” at 2 PM.") with a **Plan it** button, instead of asking a question the notification can't answer.
- **Morning note:** only on days something is due or planned. "Due today: Essay. “Essay” is planned for 2:00 PM."
- **Before a planned block:** off, or 5, 10, 15 or 30 minutes before each focus block ("“Essay” in 10 min"), with **Done** to tick it off from the notification.

Each is optional, so you choose how many you get. Runa keeps them up to date even when it's closed, by re-reading your calendar in the background now and then, and clears its own out-of-date ones whenever it runs: last night's "Tomorrow: …" once that day has started, a morning note once its day is over, a block reminder once the block ends or the to-do is done. None names an event from your calendar.

### Settings

The gear on the home screen (or **Settings**, ⌘, on the Mac): the look, fifteen accent colours (six flagship architectural swatches including monochrome **Slate**, plus nine more), how the day is drawn (bar, ring or line), Day or Night, which calendars count (every calendar counts unless you turn it off, including ones you add later), your usual hours, notifications, what Runa watches for, and on-device intelligence. **Home** sets how much the home screen shows: **Simple** (what to do next, your day drawn, your to-dos, and what's still open tonight), **Standard** (everything, kept light) or **Full** (everything, plus each to-do's difficulty and size in words, how hard each event is, and how the levels are tuned). **Choose sections** switches each part on or off; what to do next always shows. Setup asks the same question on the look step. People do better with an interface they shape than one that rearranges itself (Findlater & McGrenere, 2004), so Home never hides a section on its own.

### Looks

Runa comes in seven looks, picked in setup (the screen changes as you tap, so you choose by seeing) and changeable in Settings. Each sets the palette, type weight, line weight and surface together, so no combination looks like a mistake. The accent, Day or Night and how the day is drawn combine with any of them. Every look has the same rounded buttons and corners (the harder looks were squared off until build 16), and the accent is one solid colour wherever it appears: never a paler tint of itself, and never tinted glass. Cards, rows and unpicked chips sit a step lighter than the page, by day as well as at night. Until build 17 every look but Clay darkened them by day, which took the darker day accents just under readable contrast on a card (apricot 4.2:1 in Soft); Volt's page is already white, so its cards stay outlined.

- **Soft:** warm off-white or warm near-black, pastel accents, Inter Medium. How Runa first looked, and what anyone who set up before build 13 keeps.
- **Graphite:** neutral near-black or off-white, signal orange, Inter Bold, a heavier line.
- **Steel:** blue-black or blue-grey, cobalt, Inter SemiBold.
- **Volt:** black or white, acid green, Inter ExtraBold, outlined cards. By day the acid green is too light to read on white, so Volt is a deep olive by day (text, lines and buttons alike) and acid green by night.
- **Carbon:** gunmetal black or brushed aluminium, red, Inter Bold, panels lit from the top like machined metal. Red was kept out of Runa until build 14 because it reads as a warning; here it's only ever the colour you picked for "now", never a sign that something is wrong.
- **Clay:** warm sand or dark clay, cream text at night, moss, Inter SemiBold. Depth comes from lightness, not shadows or glass (the lifted cards started here). Clay's night is as dark as Soft's but eight times as colourful; it can't be lighter, because every accent has to stay readable on its cards too (cobalt is the limit).
- **Slate:** studio light grey (`#F1F2F4`) by day so pure white (`#FFFFFF`) cards lift cleanly, true obsidian (`#0A0B0D`) at night with elevated graphite (`#16181C`) cards, electric cobalt (`#0B45EB` / `#569BFF`), Inter SemiBold. Runa's flagship glass-capable look: floating navigation chrome (bottom dock, pill switchers, circular Settings/Back buttons) uses neutral Liquid Glass with subtle specular rims and automatic solid opaque fallbacks under Reduce Transparency or Increase Contrast, while data cards stay solid and high-contrast. The other six looks stay quiet matte.

A look changes colours and weight, never the shape of your day or its controls: position is time in every form and every look. (Until build 15 each look drew the line with its own mark: pulses, arcs or spikes. Switching looks then reshaped your day, which read as something broken, so the line is loops in every look now.)

Every look is tested against every accent, by day and by night, for readable contrast (`PaletteTests`).

### The icon and the opening

The icon is the ribbon R: one ribbon that folds into the letter, its salmon side showing after the twist, and a bead where it crosses. Since build 16 it sits on Soft's background (warm near-black at night, warm off-white by day, one icon for each on iOS 18 and later) and its salmon is the app's salmon, so the icon, the opening and the app read as one surface and one colour.

The first time you open Runa, and when you come back after three hours or more away, the R shows on that background for about a second, then fades into the home screen, where the day draws itself in. Otherwise you go straight in. Runa is an app you open to glance at, often several times a day, and a pause on every open would be a wait (Apple's guidance is the same: a launch screen isn't a splash screen). Coming back from another app never shows it, because iOS keeps Runa in memory; the hours rule is for when Runa really starts again, which for people who swipe their apps closed is every time. The R is on the system launch screen, which iOS shows while Runa loads on every start and can't show only sometimes, so on a quick start it's there for that moment and fades at once instead of cutting to the app. With Reduce Motion on it only fades. The Mac has no opening.

---

## How it's built, and why

Each choice below comes from research in human factors and HCI. Sources are at the end.

- **It suggests; you decide.** Runa finds the time, but nothing goes on your calendar until you tap. That's a deliberate level of automation (Parasuraman, Sheridan & Wickens, 2000).
- **Planning is the point.** Deciding *when* you'll do something makes you much more likely to do it (Gollwitzer, 1999), and planning an unfinished task stops it nagging at you (Masicampo & Baumeister, 2011).
- **Undo instead of "Are you sure?"** Making mistakes cheap to reverse costs less than confirming every action (Norman, 2013).
- **Your answers change what it says next.** An assistant should be easy to dismiss, remember what you just did, learn from it, and let you decide how it adapts (Amershi et al., 2019, guidelines 8, 12, 13 and 17). So every insight can be answered, finishing a to-do closes what was about it, and Runa asks before it stops showing a kind of insight instead of deciding for you.
- **Calm by default.** Few notifications, nothing flashing, no streaks or rewards (Weiser & Brown, 1996; Ancker et al., 2017; Deci, Koestner & Ryan, 1999). Calm isn't pastel: in every look, one accent colour on a neutral screen marks only what's happening now and what you've picked, which is what makes it stand out at a glance (Treisman & Gelade, 1980).
- **It's yours.** People customise partly to express who they are, not only for control (Marathe & Sundar, 2011), so setup asks you to pick a look instead of handing you one.
- **You say how hard something is, and Runa believes you.** No checking back afterwards.
- **A line, not a ring.** Position along a straight line is the easiest kind of chart to read accurately (Cleveland & McGill, 1984). The Week screen stacks seven of them on one clock for the same reason.
- **Show the week, not a score of it.** What helps you plan is seeing where your days are heading (situation awareness; Endsley, 1995), so Week shows the days themselves and lets you act on them, rather than reporting numbers about them.
- **Urgency is worked out, not asked.** A due date alone says little: Friday is relaxed on an empty week and tight on a packed one. Runa counts the free time before it instead (slack, as in least-slack-first scheduling).
- **Your calendar's own editor for new events.** A typed event opens Apple's event sheet, filled in. You check and save it in the place you already trust for your calendar, and a misread time is caught there. (Events from a list are saved by Runa, with the time shown before you add and Undo after, since a list can't open a sheet for each.)
- **It says what it's based on.** The card shows whether it's using general settings or ones tuned to you, so you can trust it as much as it deserves (Lee & See, 2004).

### On-device intelligence

On iPhones and Macs with Apple Intelligence, Apple's on-device model helps with three small jobs:

1. **Reading event titles.** Is "Session with Maya" a private appointment? Is "PSET 4" a deadline? Is "Sertraline 8am" a reminder to take medicine?
2. **Reading a to-do line** the rules missed: "econ essay, couple hours, by friday".
3. **Wording the day** in one sentence on the card.

The rules decide everything else: every number, every insight, every suggested time. The model only reads and words. Its sentence is checked before it's shown and thrown away if it mentions a time, name or length that isn't in the facts, or if its times don't add up (they go backwards, or a range ends where it starts).

- **You can always see where it was used.** Anything the model did is marked **✦**. Tap the mark to see what it did, and fix it in one tap if it's wrong (Amershi et al., 2019; Dietvorst, Simmons & Massey, 2015).
- **Nothing leaves the device.** There's no cloud model, even as a fallback.
- **Without Apple Intelligence** (older iPhones, or switched off), Runa runs on its rules and works the same. It still understands phrases like "end of the week", "in two weeks" and "a couple hours". You can mark any event private or as a deadline yourself (long-press it).

### Private appointments

Events that look like health or personal appointments (doctor, dentist, therapy…) **count as busy time**, because you can't be anywhere else then. But Runa **never names them, never asks about them, and never learns from them**. Runa makes no medical claims.

**Medicine.** A reminder to take medicine ("Meds", "Take pills", "Insulin", or a drug's name when the on-device model reads it) is private in the same way, and it **takes no time**: it isn't counted as busy or as load and doesn't split your free time, because a calendar makes new events an hour long by default and a pill would otherwise cost an hour of free time every day. It's listed as "Private" among your events, never drawn on the day, never moved, never suggested around, and Runa never reminds you to take it or asks whether you did; that's the Health app's job, not a planner's. Only events up to an hour count as medicine, so a class or a shift with one of those words still takes its time. Long-press → **Not private** if Runa got it wrong.

**No calendar events named on the lock screen.** The evening summary says when tomorrow starts, not with what ("Starts 9 AM"), and "Something's due tomorrow" rather than the deadline's name, because notifications show where other people can see them, and no word list catches every private title. To-dos you typed into Runa can be named. The card in the app still names everything.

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

In the evening Runa may ask "How heavy did today feel?" (1–5, or skip). Each answer pairs the calendar's score with how the day felt. Over time Runa moves the light / steady / heavy cut-offs to where your days actually change, but only if busier days really did feel heavier (Paas, 1992). Everything is computed on your devices; no model is trained anywhere.

**The scorecard** (Week → Looking back) scores Runa's own plans, from what's already on your device: how many planned blocks ended with the to-do done that day, which part of the day your planned work tends to get done in, what you did with Runway drafts, and how often light / steady / heavy matched how a rated day felt. Each line appears only once there's enough behind it. Once at least 6 blocks have been judged, Runway leans toward the parts of the day where your planned blocks get done (a part of the day with a poor record costs it up to two hours' worth of load), so planning learns from what you do, not only from how hard you said something is. Judging from your own record of similar work is the standard fix for over-optimistic plans (Kahneman & Tversky, 1979). Nothing is sent anywhere; the Runway counts have no names or times.

### When Runa asks

Runa asks one other question, and only when the answer matters: how hard a kind of event is. For every event this week you haven't rated, Runa works out what easy, medium and hard would each make of the days it's on. If no answer would move any day between light, steady and heavy, Runa doesn't ask. When one would, Worth knowing asks about the event that changes the most days and says which: "How hard is “Work shift”? Your answer decides whether tomorrow reads steady or heavy." The answer counts straight away for every event with that name, and the line underneath shows what it changed, with Undo. Runa asks once a day at most, "Not now" puts that event off for two weeks, and private events are never asked about.

This is value of information (Howard, 1966): an answer is worth what it changes about a decision. It follows David Blackwell's way of measuring information by the decisions it improves, not by how much of it there is (Blackwell, 1951, 1953). Runa doesn't use Blackwell's theorem itself, which compares sources of information across every possible decision; Runa has one decision to protect, how each day reads, so the plain check is the right tool. Asking has a cost too (Horvitz, 1999), hence once a day and "Not now".

### Numbers we chose

These are our starting values, not figures from the research. They're what testing is meant to check.

| What | Value |
|---|---|
| Light / steady / heavy | below 0.40 / from 0.40 / from 0.65 (until tuned to you) |
| Switching cost | +0.03 per back-to-back pair, +0.02 per gap under 30 min (5 each at most) |
| To-do padding | +25% |
| Heavier / lighter week | 1.25× / 0.7× your usual week, for the part of the week still ahead. Your usual is the middle of your last 4 weeks, and only once 3 of them had 2 h or more booked; the detail lists all 4. Lighter also needs days 4–7 to hold at least a third of what they usually do (an empty end of the week is usually unplanned, not free) |
| Coming up | 1.3× your usual and 4 h over it, or 3+ things due |
| No break | 3 h of two or more events with gaps of 10 min or less (one long event isn't "no break") |
| Packed / busy / light part of the day | 70% / 40% / 10% booked |
| TIGHT | free time before it's due < 2× the time it needs |
| Where a to-do goes in a day | hard: the roomiest free stretch; easy: the shortest gap it fits; medium: the first |
| "at 7" with no am/pm | 7–11 morning, 12–6 afternoon |
| New event length | 1 hour, or the size you said (2 hours at most) |
| Focus block length | the to-do's padded time, up to the next quarter hour (45 min, 2 h; 2 h at most at a time) |

---

## Your data

- **Your calendar is read on each device** through Apple's EventKit and never uploaded. Any account the Calendar app has works: iCloud, Google, Outlook.
- **Runa writes to your calendar only when you tap:** a "Focus · …" block when you plan a to-do (undoable), an event you save yourself in Apple's event sheet, or an event from a list you add (its time is shown in the row before you add, and Undo takes it off).
- **What Runa stores** (to-dos, ratings, your answers) lives in **your own iCloud** and syncs between your devices. Nobody else can read it, including the developer. So do a few settings that are about you rather than the device: your usual hours, events you've hidden, what Runa watches for, and the Worth knowing rows and questions you've answered (iCloud key-value storage). Calendars you've turned off, notifications and looks stay on each device: calendar identifiers differ between devices, and notifications are meant for one device only.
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
Design/AppIcon/      the icon: the original ribbon renders, and refresh.py, which makes
                     every icon size and the opening screen's R from them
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
- Blackwell, D. (1951). Comparison of experiments. In *Proceedings of the Second Berkeley Symposium on Mathematical Statistics and Probability* (pp. 93–102). University of California Press.
- Blackwell, D. (1953). Equivalent comparisons of experiments. *Annals of Mathematical Statistics, 24*(2), 265–272.
- Ancker, J. S., et al. (2017). Effects of workload, work complexity, and repeated alerts on alert fatigue in a clinical decision support system. *BMC Medical Informatics and Decision Making, 17*, 36.
- Buehler, R., Griffin, D., & Ross, M. (1994). Exploring the "planning fallacy": Why people underestimate their task completion times. *Journal of Personality and Social Psychology, 67*(3), 366–381.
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
- Nielsen, J. (1993). *Usability Engineering* (ch. 5, response times: 0.1 s, 1 s, 10 s). Academic Press.
- Norman, D. A. (2013). *The Design of Everyday Things* (Revised ed.). Basic Books.
- Paas, F. G. W. C. (1992). Training strategies for attaining transfer of problem-solving skill in statistics: A cognitive-load approach. *Journal of Educational Psychology, 84*(4), 429–434.
- Parasuraman, R., Sheridan, T. B., & Wickens, C. D. (2000). A model for types and levels of human interaction with automation. *IEEE Transactions on Systems, Man, and Cybernetics, Part A, 30*(3), 286–297.
- Pousman, Z., & Stasko, J. (2006). A taxonomy of ambient information systems: Four patterns of design. *Proceedings of AVI 2006*, 67–74.
- Reeves, B., & Nass, C. (1996). *The Media Equation*. Cambridge University Press.
- Shneiderman, B. (1996). The eyes have it: A task by data type taxonomy for information visualizations. *Proceedings of the 1996 IEEE Symposium on Visual Languages*, 336–343.
- Sirois, F., & Pychyl, T. (2013). Procrastination and the priority of short-term mood regulation: Consequences for future self. *Social and Personality Psychology Compass, 7*(2), 115–127.
- Tractinsky, N., Katz, A. S., & Ikar, D. (2000). What is beautiful is usable. *Interacting with Computers, 13*(2), 127–145.
- Treisman, A. M., & Gelade, G. (1980). A feature-integration theory of attention. *Cognitive Psychology, 12*(1), 97–136.
- Weiser, M., & Brown, J. S. (1996). Designing calm technology. *PowerGrid Journal, 1*(1).
- Xie, J., Zhang, K., Chen, J., Zhu, T., Lou, R., Tian, Y., Xiao, Y., & Su, Y. (2024). TravelPlanner: A benchmark for real-world planning with language agents. *ICML 2024*.
- Zhu, M., Yang, Y., & Hsee, C. K. (2018). The mere urgency effect. *Journal of Consumer Research, 45*(3), 673–690.

### Type

- **Inter** by Rasmus Andersson, for text.
- **Martian Mono** by Evil Martians, for times and numbers.

Both use the SIL Open Font License 1.1 and are bundled unchanged (converted to TTF) in `Runa/Runa/Fonts` with their licences.
