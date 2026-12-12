# Audit of what Runa says (Dec 12, 2026)

A tester's screenshot showed the day card saying "Work Out, 5 PM to 5 PM" and the same end time three times. The earlier walk-through had read the code screen by screen and missed it, because bugs like that only appear with a real calendar at a real time of day. So this audit ran Runa's rules over 28 realistic days and read every sentence they produce, the way someone who just opened the app would. The days included the tester's evening, an empty first launch, a night shift, a fragmented day, overdue to-dos, a day that ends at 2 AM and a crunch two weeks out. The sentences checked were the day card, Worth knowing, the question, to-do times and Coming up. The sentences the app builds itself (the line above the day, notifications, receipts) were read in code.

Run it again any time: `swift run RunaAudit` (Tools/RunaAudit). Add a scenario for any screenshot that reads wrong.

## Fixed in build 18

| What Runa said | Why | Now |
|---|---|---|
| "“Problem set 4 due” today, and no free hour before it" on a day free 10 AM–5 PM | Each day's longest free stretch was dropped if it ran past the deadline, instead of being cut off at it | "“Problem set 4” due today. Most free time before it: today, 10 AM–5 PM." |
| "Not enough free time for what's due Friday … You have 0h free before then" (on Saturday, for an overdue to-do) | Overdue to-dos were described by their past due day | "Not enough free time today for what's overdue … There's no free time today." Also "needs", not "need". |
| "due overdue", "before it's due overdue" | The day word "overdue" dropped into "due …" | "overdue", "It's overdue." |
| "Your only free stretch that fits" for a whole free day | Said whenever one time was offered, which is often one long stretch, or the rest offered for another to-do | "It fits before it's due tomorrow." |
| An essay offered only tomorrow on a free Monday | Once one to-do took 9 AM, the whole free day was skipped for the next | The next to-do's time starts after the first one's |
| Today "heavy" on Week at 11:40 PM with nothing booked | With no awake time left, the day counted as full | Light once it's over |
| "Today: 9h with no break … Even 10 minutes between meetings helps" for a wedding | One long event counted as an unbroken run | Two or more events, back to back |
| "Booked until 11 PM" beside NO BREAK "6 PM–2 AM" | The headline stopped at the day's end | "Booked until 2 AM" |
| Tomorrow's card: "Put “Study for exam” in 9–10:52 PM? It's due today." (exam at 9 AM) | Any to-do due that day or later could be offered, at any time of day; "due" was said from the card's day | Never after it's due; said from today, like the DUE row |
| "Put “Clean room” in 2–2:45 PM?" with taxes overdue | Overdue to-dos were never offered | The overdue one comes first: "It's overdue." |
| "Short turnaround today night" | | "Short turnaround tonight" |
| A 12:30 AM event missing from a day that ends at 2 AM ("free 11:30 PM–2 AM") | Events were read midnight to midnight | Read through the day's end |
| 9:37, 8:52, 10:52 PM block ends | Padded minutes (30 min × 1.25) | To the quarter hour: 45 min, 2 h |
| "then free from 4 PM", FREE "4–11 PM", ENDS "4 PM" | ENDS repeated the FREE row | ENDS only when it says something new; never a deadline's time |
| DUE "Problem set 4 due · 5 PM" | | "Problem set 4 · 5 PM" |
| "Nothing else booked today." with nothing booked at all | | "Nothing booked today." |
| Week receipt "Added “Focus · protected with Runa”" | | "Added focus time" |
| "Got it: Today: 6h with no break" | Two colons | "Got it. Today: 6h with no break" |

Tests: each fix has one in `Tests/RunaCoreTests` ("The audit of Dec 12" section). 111 tests pass.

## Your calls (not changed)

Recommendation first in each.

1. **The ✦ sentence on the day card.** On the tester's card it only restated the headline, and it was the one wrong line. Recommend dropping it from the card and keeping the model for reading event titles and to-dos. Seeing an algorithm make one mistake costs trust fast (Dietvorst, Simmons & Massey, 2015).
2. **Your own focus blocks make an evening "packed" and "heavy".** On the tester's evening, 4 of the 6 booked hours were blocks they planned with Runa. Recommend counting them but saying so: "Booked until 10:52 PM, 4h of it your plans."
3. **"LEVELS: TUNING · 4 OF 14 DAYS RATED"** means nothing to someone new. Recommend plain words ("Based on general settings until you've rated 14 evenings"), or moving it beside Week's ring.
4. **Advice in Worth knowing.** "Even 10 minutes between meetings helps." and "Saturday looks light: a good day to recover." are advice with no source behind them, and edge toward wellness. Voice.md says describe, don't advise. Recommend cutting both to the facts.
5. **"A lighter week than usual … Room for something you've been putting off."** It shows beside overdue to-dos and a heavy today, because the week compares calendar hours only, by design. Recommend saying it only when nothing is overdue or tight, or pointing at what is.
6. **Level and headline can disagree.** The header says "light" over "Packed afternoon" (the whole rest of the day is light), and "steady" over a day that reads light, because a deadline raises the level a step. Recommend explaining the level in the day sheet, or dropping the step for deadlines.
7. **TIGHT ignores the due day itself.** A to-do due tomorrow counts only today's free time, so "Laundry, due tomorrow" is TIGHT with all of tomorrow morning free. The rule is documented ("before the due day"). Decide whether a to-do with no time should count its due day's morning.
8. **Wordy headlines for nearly empty days.** "Open morning, light afternoon, open evening." for one appointment. Recommend "Mostly open." when no part is busy or packed.
9. **Plain focus time offered late.** "Keep 10–11 PM for focused work?" in the last hour of the day. Recommend not offering plain focus time in the last two hours.

## Not covered here

- Layout and spacing: needs the Mac (Testing/SpacingCheck.md).
- What the on-device model actually writes: needs a device with Apple Intelligence. The check now throws out sentences whose times go backwards.
- Onboarding copy: covered in the Dec 12 polish pass.

## Check on the phone with build 18

- A booked evening: one "Booked until …", no NO BREAK or ENDS repeating it, plans labelled PLANNED, "Focus time" for a block with no to-do.
- Week late at night: today isn't heavy.
- A deadline on a free day: Worth knowing offers times, not "no free hour".
- The widget's level matches the card's.
