# Runa: first test, 10 people, 2 weeks

## Before sending the invite

- [ ] Build compiles, and you've used it yourself for 3–4 days without crashes.
- [ ] CloudKit schema deployed to **Production** in the CloudKit Console. TestFlight builds use production, and without it sync fails silently.
- [ ] Onboarding works from a fresh install (delete the app, reinstall, go through setup).
- [ ] Evening summary arrives at the set hour and reads sensibly.
- [ ] Insights screen shows something on a heavy week and stays calm on an empty one.
- [ ] TestFlight "What to Test" note filled in (paste the "What to look for" section of TesterBrief.md).

## Who (aim for a mix)

| Kind of calendar | Why | How many |
|---|---|---|
| Meeting-heavy (sales, management) | Tests the heavier-week and no-break insights | 2–3 |
| Student with Outlook or Google | Tests account setup and deadlines | 2–3 |
| Fairly empty calendar | Tests whether Runa stays quiet instead of saying something silly | 1–2 |
| Shifts or irregular hours | Tests the waking-hours assumption | 1–2 |

## Timeline

- **Day 0:** send the brief and the invite. Check that each person has finished setup.
- **Day 3:** one message: "Anything confusing so far?" Fix any blocker the same week.
- **Day 14:** send the survey (Survey.md). Call anyone who said Runa told them nothing new.

## Success criteria (decided now, before the results come in)

- 6 of 10 say Runa told them something new at least once or twice (Q1).
- Nobody turns the evening summary off because it was annoying (Q4).
- No more than one person reports Runa being "often" wrong (Q2).
- No crash that stops someone using the app.

If Q1 misses, the next step is better analysis, not more features. If Q2 misses, the thresholds are off: look at which insight was wrong and for which kind of calendar.

## Not in this round

The Lock Screen widget, the Live Activity, an LLM, and email. Each adds setup without testing the main idea.
