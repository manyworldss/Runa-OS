# Runa: end-of-test survey

Send this on day 14, by form or by text. It has six questions (seven for anyone on build 17 or later), plus your tester code, look and how your day was drawn, and takes about three minutes. Keep the wording the same for everyone so the answers can be compared; skip 5b for anyone who ended on an earlier build.

0. **Your tester code** (from your invite, like T04): ______
   *Optional, for us:* note the build they were on at the end (TestFlight shows it), and whether they were signed into iCloud.

0b. **Which look did you use most?** (Settings → Look)
   Soft / Graphite / Steel / Volt / Carbon / Clay (Clay from build 17)

0c. **How was your day drawn at the end of the two weeks?** (Settings → Look)
   Bar / Ring / Line / Not sure
   *Why that one? If you changed it, what made you change?*

1. **Over the two weeks, did Runa tell you something about your schedule you didn't already know?**
   Never / Once or twice / Several times / Most days
   *If it did, what was it?*

2. **Was Runa ever wrong about how heavy a day was?**
   Never / Once or twice / Often
   *If it was, which day, and what was it really like?*

3. **Was any insight or notification annoying, confusing or worded strangely?**
   *Free text. Quote it if you can.*

4. **The evening summary: what did you usually do with it?**
   Read it and it helped / Read it, didn't change anything / Swiped it away / Turned it off / Never turned it on

5. **Did you ever put something on your calendar from Runa (a suggested time for a to-do, or a focus block), or say how hard a day or event was?**
   Put something on my calendar / Said how hard something was / Both / Neither
   *If neither, why not?*

5b. **Only if you were on build 17 or later** (TestFlight shows your build): **did Runa ever ask you how hard an event was, in Worth knowing?**
   No, it never asked / Yes, and I answered / Yes, and I said Not now / Not sure
   *If it asked: was it worth answering, and did the reason it gave (which day your answer would change) make sense?*

6. **If Runa disappeared from your phone tomorrow, how would you feel?**
   Very disappointed / Somewhat disappointed / Not disappointed
   *What's the one thing that would make it worth keeping?*

---

## Why these questions (notes for us, not for testers)

- **Q0** links answers to the roster in Plan.md (build, calendar kind, iCloud) without collecting names or emails. Keep the roster off anything you share.
- **Q0b** records the look, because how something looks changes how usable people rate it (Tractinsky, Katz & Ikar, 2000). Testers pick their own look, so it differs between them: compare answers with it in mind rather than letting it hide in the results. Runa sends nothing back, so asking is the only way to know.
- **Q0c** records which form each tester kept (Bar, Ring or Line) and why. Runa sends nothing back, so, as with the look, asking is the only way to know. Read it with two cautions. Bar is the default and most people never change a default (Johnson & Goldstein, 2003), so a tester on Bar may simply never have looked; anyone who switched made a real choice, and their "why" is the useful part. And what people prefer isn't always what they read best (Nielsen & Levy, 1994): a tester who loves the ring may still misjudge their free time on it. Don't conclude a form is better because the people who kept it liked Runa more.
- **Q1** tests the main claim: the insights tell people something new. A tool that only tells people what they already know has nothing to offer them.
- **Q2** checks calibration. People trust and rely on automation when it's accurate, and stop using it after it's visibly wrong (Lee & See, 2004). One example of a wrong day helps more than a score.
- **Q3** collects the exact words people quote back. That's how we fix the voice.
- **Q4** tells us whether the evening summary was read or just tolerated.
- **Q5** tells us whether the optional actions get used at all. If nobody rates anything, the tuning to each person never happens, and that's worth knowing early.
- **Q5b** (build 17 and later only) checks Runa's one question of its own, which it asks only when an answer would change how a day reads (README, "When Runa asks"). Read three things. Whether it came up at all: "never asked" from everyone means testers' days rarely sit near a cut-off, or the rule is too strict. Answered against Not now: mostly Not now means the question costs more than it gives, the trade-off Horvitz (1999) describes. And whether the reason made sense: saying why is what lets someone check the question (Amershi et al., 2019, guideline 11). Testers who got build 17 late saw it for fewer days, so put each answer next to their build date in Plan.md. Only build 17 testers see it, so don't read a difference in Q1 or Q6 between them and testers on 16 as the question's doing: they also had Clay and a few more days of Runa.
- **Q6** is Sean Ellis's "very disappointed" question, a common product-market-fit check. With 10 people it isn't a statistic. Read it as a conversation starter.

With 10 testers, treat every answer as a story to follow up on, not a percentage. A two-minute call with anyone who answers "Never" to Q1 is worth more than the whole form.
