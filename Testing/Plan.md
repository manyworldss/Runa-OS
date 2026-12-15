# Runa: first test, 10 people, 2 weeks

## Before sending the invite

- [ ] Build compiles, and you've used it yourself for 3–4 days without crashes.
- [ ] CloudKit schema deployed to **Production** in the CloudKit Console. TestFlight builds use production, and without it sync fails silently.
- [ ] Onboarding works from a fresh install (delete the app, reinstall, go through setup).
- [ ] Evening summary arrives at the set hour and reads sensibly.
- [ ] Week screen shows something on a heavy week and stays calm on an empty one.
- [ ] Spacing pass on a real phone (smallest and largest you have, and Text Size at its largest): see `Testing/SpacingCheck.md`.
- [ ] TestFlight "What to Test" note filled in (paste the "What to look for" section of TesterBrief.md).
- [ ] In App Store Connect, App Information: name **Runa: Day Planner**, subtitle **Built on how attention works**. TestFlight shows this name.
- [ ] Each tester has a code (T01, T02…) written into their copy of TesterBrief.md, and a row in the roster below.

## Who (aim for a mix)

| Kind of calendar | Why | How many |
|---|---|---|
| Meeting-heavy (sales, management) | Tests the heavier-week and no-break insights | 2–3 |
| Student with Outlook or Google | Tests account setup and deadlines | 2–3 |
| Fairly empty calendar | Tests whether Runa stays quiet instead of saying something silly | 1–2 |
| Shifts or irregular hours | Tests the waking-hours assumption | 1–2 |

## Roster (private: never share this file's filled-in copy)

Codes keep names and emails out of the feedback and survey. Only this table links a code to a person, so keep the filled-in version somewhere private, not in the repo.

| Code | Kind of calendar | iPhone / Mac | iCloud signed in? | Apple Intelligence? | Joined on build | Ended on build |
|---|---|---|---|---|---|---|
| T01 | | | | | | |
| T02 | | | | | | |
| T03 | | | | | | |

"Apple Intelligence?" matters because the ✦ features only run on phones that have it; everyone else gets the plain rules. Compare the two groups' answers to Q1 and Q3.

## Builds during the test

A new build mid-test changes what people are using, so log every one here and read the day-14 answers against it.

| Build | Date | What changed for testers |
|---|---|---|
| 4 | | First build sent out. |
| 5 | | Add bar above the keyboard; voice lists (on-device); pick a slot after a spoken list; tap a to-do to edit; ✦ marks and the model's record in Insights; the day line at the top; Day / Night choice; widget follows the phone's appearance. |
| 6 | Dec 9 | Build 5's upload was cut off, so this is the first with everything listed for 5, plus: onboarding says concretely what Runa does (three steps with examples). |
| 7 | Dec 9 | To-do lines understand looser dates and sizes ("end of the week", "next Friday", "a couple hours", "Dec 18"); long-press an event to mark it private or as a deadline. |
| 8 | Dec 9 | Choose the accent colour (Setup); salmon deepened by day for contrast; listed as "Runa: Day Planner". |
| 9 | Dec 9 | Settings screen (gear on Home): look, calendars, your day, evening summary, what Runa watches for, intelligence; undo for deleting and completing to-dos; Home says when calendar access is off; pull to refresh. |
| 10 | Dec 10 | Morning note; Insights look ahead (a heavy week coming) and back (how planned to-dos went); ten accent colours; clearer day line; voice learns your words; background refresh. Fixes: iCloud changes now arrive in the background, not only when you open the app. |
| 11 | Dec 10 | Insights becomes **Week**: seven day lines to plan into, with a Sunday look back. TIGHT tag and tightest-first to-dos; hard to-dos get roomy stretches, easy ones short gaps. A time in the add bar offers Add to calendar (Apple's sheet). Voice shows a line drawn by your voice. Day line: planned to-dos in the accent, a "what's next" label, draws itself in. Hide events that aren't relevant; push a planned to-do to a later time; the day card no longer shows a stale "Added". Spacing fixes on Home for small phones and large text. |
| 12 | Dec 10 | Warm off-white day look (was sage), launch screen to match. Voice: a live loop that swings each to-do it hears into a fan, like the icon. Home: to-dos right after the card; "when to do" suggestions only on Week; today's card no longer repeats the day line; headline says when to-dos make a light day heavy. Setup steps slide, answering the card resolves in place, counts roll. Day peek opens at half height. |
| 13 | Dec 11 | Worth knowing can be answered: **Got it**, or **Done** for a deadline, with Undo; deadlines offer times to block, and blocking one quiets it. Finishing a to-do quiets the calendar deadline it's for and its focus block stops counting as a plan (day line, Week, morning note); the receipt offers **Free up** for a block still ahead. Calendar changes reach Week at once. The Mac gets the to-do receipt (Undo, Free up). **Looks:** pick Soft, Graphite, Steel or Volt in setup (new step 2) or Settings; three strong accents (signal, volt, cobalt). Existing testers stay on Soft until they change it. Each look has its own day-line mark (loops, pulses, arcs, spikes); a finished day still gathers into the loop fan. Voice: the line draws as you talk, each to-do setting into it as a mark (replaces the glowing fan). The day card says "today" for something due today (it said "this day"). |
| 14 | Dec 11 | **Fixes:** picking a look no longer replays the day line from the left when you come back to the home screen (it read as your progress restarting). Calendars: Runa now saves the ones you turned off, so a calendar added later, or one that comes back from a sync with a new ID, counts instead of silently dropping out (which could leave only Runa's own blocks showing). **Voice:** an orb that follows your voice; each to-do heard settles as a bead on its ring. **Carbon** look with a red accent. A packed day's headline always says where it gives (first break, a free stretch, or when it opens up), on the card and in the evening notification. **Still to come** (the events, renamed so it isn't a second "Rest of today") is a card that opens the whole day; so does the day card's header. The day sheet adds your focus blocks (Done, Free up) and every event. Week rows name the day's events. **Looking back** is a real button. A packed day's headline says "First break 12–1 PM" (it said "Free", above a FREE row naming a different stretch). |
| 15 | Dec 11 | **Your day, drawn three ways:** pick **Bar** (new default: a timeline that fills in as the day goes, hours underneath), **Ring** (the day on a 24-hour dial, free time left in the middle) or **Line** in setup or Settings → Look. Week rows and the day sheet follow the choice; tomorrow's card shows the new bar instead of the thin strip. The line now draws loops in every look (the pulses, arcs and spikes are gone). Existing testers move to Bar; Line is one tap away in Settings. **Fix:** the bar and ring always finish drawing in (the bar could stop partway through the day and the ring stay empty). |
| 16 | Dec 11 | **Rounded everywhere:** every look now has capsule buttons, round ticks and Soft's corners (Graphite, Steel, Volt and Carbon were squared off). **One accent, one colour:** buttons and picked chips are the solid accent, not tinted glass or a paler tint, so a screen never shows two versions of it; Volt is olive by day and acid green by night, buttons included. **Medicine:** reminders to take medicine ("Meds", "Take pills", "Insulin") are private and take no time: not busy, not load, never drawn, listed as "Private". The evening summary says when tomorrow starts, not with what ("Starts 9 AM"). **Opening:** the first time you open Runa, and after three hours or more away, the R shows for about a second on the default background, then fades into the home screen as the day draws in; any other open goes straight in. **Icon:** the same ribbon R on Soft's background, a light icon by day and a dark one at night (iOS 18+), with the app's salmon. |
| 17 | Dec 12 | **Clay**, a sixth look (Settings → Look): warm sand by day, dark clay at night, cream text, moss accent, Inter SemiBold. Its cards, rows and unpicked chips sit lighter than the page by day too (the other looks darken them by day). Nobody is moved to it; testers on another look see no change. **Runa asks only when it matters:** Worth knowing may ask how hard an event is (Easy, Medium, Hard, or Not now), but only when an answer would change whether a day reads light, steady or heavy, and it says which day. Once a day at most; never about private events. |
| 18 | Dec 12 | **Lighter cards in every look:** cards, rows and unpicked chips sit a step lighter than the page by day, not darker, so accent-coloured text on them reads in every look (it was just under 4.5:1 in Soft, Steel and Carbon). Volt's stay outlined on white. **Widget, redone:** Runa's typefaces, and the day drawn as in the app: a ring (small, free time left in the middle), a bar with its hours (medium), and a new large size with the week as seven bars; it updates every quarter hour so "now" stays true. **Polish:** one calendar card when calendar access is off (there were two); the day card says "tuned to you" only once your ratings have actually moved the levels and you've rated 14 days, the same count as Week's ring (it said tuned after 7, even when nothing had been learned); Week's "what makes your days heavy" points to where you set it (it named a gesture that doesn't exist); the ring labels its hours 6 AM / 12 PM / 6 PM (it said 6 on both sides); "Lab in 1h" (it said "1h 0m"); small grey labels at full strength; bigger tap targets for Settings, Week, Skip, the evening rating and dismissing a note. **The day card, from a tester's screenshot (Dec 12):** a to-do with a focus block on the calendar counted twice toward light / steady / heavy (as booked time and again as a to-do), so a planned evening read heavier than it was; now it counts once, as its block, on the card, Week, the widget and the score saved with an evening rating. The ✦ sentence said "Work Out, 5 PM to 5 PM. Then 6 hours, 4:51 PM to 10:52 PM": every time was real, so the check passed it; sentences whose times go backwards or whose range ends where it starts are now thrown away. "No break before 10:52 PM" (eight minutes before the day ended) is now "Booked until 10:52 PM", and the card no longer repeats it as a NO BREAK or ENDS row. "Nothing longer than 45 minutes" is "No stretch of 45 min or more left"; "+3 more" is "3 more due". A block kept for focus with no to-do in it showed as "protected with Runa" (on the card, above the day, on Week and in the day sheet); it's "Focus time" now. The plans at the bottom of the card are labelled PLANNED and line up with the facts. **Audit of what Runa says (Dec 12, 28 realistic days run through the rules, `swift run RunaAudit`; details in Testing/Audit.md):** a deadline with free time before it no longer says "no free hour before it" (each day's free time is cut off at the deadline instead of dropped); overdue to-dos say "overdue", never "due Friday" when Friday has passed or "due overdue"; "your only free stretch" is gone (it was said of whole free days), and a to-do's times move past another to-do's instead of skipping the day; today no longer reads heavy late at night; one long event (a shift, a wedding) isn't "no break"; a shift past the day's end is "booked until 2 AM", not until the day's end; tomorrow's card never suggests a to-do after it's due, and an overdue one comes first today; "short turnaround today night" is "tonight"; with a day that ends after midnight, 12:30 AM events count on the evening they belong to; focus blocks run to the quarter hour (7–9 PM, not 7–8:52); the ENDS row is dropped when FREE already starts there; DUE says "Problem set 4 · 5 PM", not "Problem set 4 due"; "Nothing booked today" when nothing was. The widget gallery's sample day no longer says it's free during its own lab. |
| 19 | Dec 13 | Nothing new: the same app as 18. Build 18 went up as TestFlight Internal Only, so it couldn't go to outside testers or a public link. Build 19 can. |
| 20 | | *(Not uploaded yet. From testers' feedback on build 19, Dec 14.)* **To-do or event:** the add bar says which it read (a time makes it an event) and one tap switches it. **Decide where it fits:** right after adding a to-do, Runa's free times plus **Pick a time…** for your own, to the minute; the day card adds **Plan it myself** next to Plan it (choose the to-do, day, exact time and length; it says what the time runs into); the day sheet's free time adds **At a time I pick…**; a to-do's editor can plan or move it to a time you pick. **Fix (older iPhones):** where Runa's own mic can't listen on-device, people used the keyboard's mic, and a whole spoken list arrived as one line; one time in it made the whole list a single appointment, so Add to calendar was the only real choice. A list in one line is now offered as a list (Return splits it), and in a list each item is its own to-do or event. **"A lighter week than usual" only with history behind it:** your usual week is the middle of your last 4 weeks, only once 3 of them had 2 h or more booked; it's compared with the part of the week still ahead (late in the evening, today is mostly gone); the detail lists the 4 weeks it's based on and says "booked so far"; and it isn't said when the end of the week is empty (more likely unplanned than free). **Calmer home:** the to-do list drops each row's "hard · half a day" (the bars stay) and outlines only dates that need you soon; Still to come drops its standing instructions and its "how hard?" on events you haven't rated (long-press → How hard, or the day sheet; Runa still asks about the one that matters); the card drops "LEVELS: …". Settings → Look → **More detail** brings all of it back. **Fixes from a simulator pass (Dec 15):** the add panels sit on a solid raised surface in every look, not clear Liquid Glass, which bent the day card's red Plan it button into a blurred patch right under the to-do's name; the to-do editor's plan actions (push to, a time you pick, the suggested time) sit above Save and Cancel, so they're seen before the button that finishes. |
| 21 | | *(Not uploaded yet. Dec 15.)* **The Week planner:** Week gains **By time** (the seven days as hour columns on one clock, events as marks in lanes where they overlap, today's column tinted, tap a free time to fit the picked to-do there, tap an event for its name and the day) and **By task** (to-dos grouped Today / This week / Later, each with Plan it or Pick… to the minute). The seven-lines view stays on the Mac. Layout rules in `Planner` (13 tests); difficulty and the level reading are unchanged. |
| 22 | | *(Not uploaded yet. Dec 15.)* **By time is now a day grid + 7-day strip** (owner's call after a UX review): one day at full width with named events and room to tap, a strip above to move between days, each day showing its booked load so the week stays comparable. Seven narrow columns couldn't hold readable names or 44 pt targets. By task unchanged; Mac keeps the lines. |
| 23 | | *(Not uploaded yet. Dec 15.)* **Craft pass (kept Runa matte and calm):** a seventh look, **Slate** (studio grey by day, obsidian and graphite cards at night, cobalt; matte, contrast-proven in PaletteTests, added without removing any of the 14 accents). **TightFigure**: display figures build digits in Martian Mono and punctuation in Inter with no negative kerning, so iOS 26 can't slice the trailing digit (the Week "32h" used negative tracking on mono). Controls go **solid under Reduce Transparency**. The Ring's geometry was audited and is already coaxial and symmetric; the calm hero card and the worked-example onboarding stay (the spec's glass chrome, 6-accent cut and dense lens hero were declined to keep Runa's identity). |

## Next builds (planned, not promised)

Ideas that came up while building 16 and 17, parked here so they aren't lost. Each is a proposal until it's decided; none is started.

Build 20 became the UX pass above (Dec 14), so the planned builds below moved up one.

**Decided Dec 15: the Week planner is build 21; difficulty and levels stay.** From the owner's feedback and a cloud session that ran out of usage mid-build (42 files, never pushed):

- **The Week planner (build 21, safe during the test).** Week gains a switch: **By time**, an hour grid with overlapping events in lanes, tap-to-time snapping and fitting a block where you tapped, with the to-do chips above it; and **By task**, the Today / This week / Later groups. The seven-lines view stays as the other mode or goes. Core layout rules (lanes, snapping, fitting) with tests first, then the two views. It changes how people plan, not what they're asked, so it can ship during the test.
- **Rebuilt here (owner's call, Dec 15).** The cloud branch isn't recovered; the planner was rebuilt locally on top of build 20: `Planner` (lanes, hours, snapping, fitting) with tests, and `WeekPlanner` (the By time grid and By task groups). That session's one-tap Add and scores removal are not adopted (below).
- **One-tap Add: defer difficulty, keep it (after the test).** Adding goes in with one tap; difficulty stays unset until Runa asks how hard, only when an answer would change the day's reading (the build 17 rule, extended to to-dos). Not dropped, not guessed: it feeds the tuning and survey Q5/Q5b. It changes what testers are asked, so it waits for the test to end.
- **Keep the level reading.** The light / steady / heavy words are the day card's core insight and what Q1/Q2 measure; the numeric score is already internal. The cloud session's "scores removal" is not adopted. Calmer surfaces continue instead (build 20's More detail). Cleaning unused score fields out of the widget snapshot is fine.

**Also safe during the test (not decided):**
- **Carbon at night: accents on its panels.** Since build 18 every accent reads on every card by day, and at night in every look but Carbon, whose panels are the most filled and lit from above: cobalt is 4.2:1 on a Carbon card at night, and Carbon's own red 4.2:1 along the lit top. Two fixes, both visible: Carbon's night panels about 60% fainter (they'd barely show), or cobalt's night shade lighter (#6690FF) for every look, which is Steel's colour. Not decided.
- **A thicker Ring.** It already draws events as rounded segments with gaps; heavier segments would read more solidly (from the Dynamic Island inspiration). Changes the Ring for everyone who uses it.

**Build 22: after the test ends** (these change what the study measures, or need more design):
- **"How heavy did today feel?" only when it matters.** The same rule as build 17's question: ask on evenings when the answer could move a light / steady / heavy cut-off. It needs a new way of learning first: Runa finds your cut-offs by fitting a line through every day you've rated, and a line needs light and heavy days as well as borderline ones, so asking only near a cut-off would starve it. Also not during the test: the evening ratings are the test's record of how days felt, and that record is only fair if any kind of day can be rated.
- **A Live Activity during a focus block Runa suggested:** "Focus · 40 min left" on the Lock Screen and Dynamic Island, never the event's name. An app can only start one while it's open (or from a widget button), or from a server, which Runa doesn't have, so you'd tap Start.
- **Clay's night lighter, like the reference image.** Only possible if cobalt's night shade gets lighter for every look (it's Steel's colour), because every accent has to stay readable on Clay's cards.

**Later, research rather than a build:**
- **Blackwell approachability (1956):** steering a week toward several targets you set (say, two free evenings and a break every day) when the calendar is out of your hands. Needs targets first, and its guarantee is long-run, so a two-week test couldn't show it.
- **Not planned:** Rao–Blackwell estimators. Invisible to people, and with Runa's small samples a median is the better estimate.

## Timeline

- **Day 0:** send the brief (with their code) and the invite. Check that each person has finished setup and is signed into iCloud.
- **Day 3:** one message: "Anything confusing so far?" Fix any blocker the same week.
- **Day 14:** send the survey (Survey.md). Call anyone who said Runa told them nothing new.

## Success criteria (decided now, before the results come in)

- 6 of 10 say Runa told them something new at least once or twice (Q1).
- Nobody turns the evening summary off because it was annoying (Q4).
- No more than one person reports Runa being "often" wrong (Q2).
- No crash that stops someone using the app.

If Q1 misses, the next step is better analysis, not more features. If Q2 misses, the thresholds are off: look at which insight was wrong and for which kind of calendar.

## Not in this round

Email, the "good stuff" suggestions (things you enjoy, after heavy stretches), and fixed-time appointments from voice. The widget and the on-device model are in, but optional: don't ask testers to set them up, and note in the roster who used them.
