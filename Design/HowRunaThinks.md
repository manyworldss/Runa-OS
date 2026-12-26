# How Runa's AI should work

A plan for later, not in any build. December 26, 2026.

**The owner:** "It needs to read it and make a decision based on the guidelines that we give on what to nudge or recommend... I'd rather it feel not like a chat bot, but a little more alive... I don't want it to be something that you're chatting back and forth with."

**In one line: Runa thinks before you ask, speaks when it helps, and you decide.**

## What's wrong with it today

"What am I forgetting?" waits for a tap. If you remember to ask, you've half remembered already. It's good for finding out whether the AI's ideas are any good. It isn't the way Runa should work.

## What a moment is

A moment is when all four are true:

1. **Something is coming.** A trip, a party, a long day.
2. **Something is missing.** It calls for a thing that isn't on your list.
3. **There's still time.** You can do something about it.
4. **You can take it in now.** You're between things, not in the middle of one.

The first three are about the hint. The fourth is about you. This is the shape used in health research for support that arrives when it's needed, called just-in-time adaptive interventions: points where the system decides, what it can offer, what it goes by, and the rules that link them. "Offer nothing" is one of the choices it has to weigh every time (Nahum-Shani et al., 2018).

## The five steps

| Step | Who does it | What happens |
|---|---|---|
| **Notice** | Code | Something changed: a new event, a new day, a to-do left behind, an hour that opened up |
| **Think** | The AI | Reads the week. Comes back with a few hints, or none. For each one: what, for which event, why it's easy to forget, the best moment to say it, the last moment it's any use, and how sure it is |
| **Check** | Code | Is the event real? Is it already on the list? Is anything private? Is there still time, and a free hour for it? |
| **Say it, or don't** | Code, from the AI's answer | Nothing, a card you can skip, the first thing on Today, or a notification |
| **Learn** | Code | What you add, skip, move or finish changes what comes up. You can see it, fix it and wipe it |

**Think early, speak later.** An iPhone app can't count on being awake at the right moment. It doesn't have to be. The calendar says what's coming, so Runa can think when something changes and set the hint for the right time.

**Why the AI doesn't get the last word.** Two reasons:

- **AI talks too much.** In a test built for this, about half of what two leading 2024 models offered wasn't wanted (Lu et al., 2024; PRISM, 2026). Newer models may do better, and we'd have to check. Staying quiet has to be designed.
- **Our own numbers say both together win.** On 70 made-up voice lists, the rules alone got 52, the AI alone got 45, and the AI with code checking it got 69. On 30 everyday ones nobody had worked on, it was 28, 18 and 28 (`Design/Instructions.md`). What matters is who does which part: the AI works out what you meant, code makes sure you said it.

## The guidelines the AI gets

These are what the owner decides, instead of every answer.

| # | Guideline | Where it comes from |
|---|---|---|
| 1 | Speak only when something is coming, something is missing, and there's time | Our test for "smart" (Dec 23) |
| 2 | Nothing is a good answer | Nahum-Shani et al., 2018 |
| 3 | The more it interrupts, the surer it has to be | Horvitz, 1999: weigh the good it does against the cost, given how unsure you are |
| 4 | Between things, never during them | Adamczyk & Bailey, 2004 |
| 5 | One thing at a time | Every extra hint costs attention |
| 6 | Say why, in a few words: "for Miami, Friday" | Amershi et al., 2019 |
| 7 | A question you can wave off, never an order | The owner, Dec 22 |
| 8 | Don't repeat what was skipped | Nahum-Shani et al., 2018, on wearing people out |
| 9 | Only what the calendar and list say. Nothing about health, mood, or who you are | Runa's rules since November |

## What makes it feel alive

No name, no face, no chat. The research says it doesn't need them.

- **It answers to what you do.** In a study with 83 babies, they followed the turn of an object with no face, as if it were looking at something, as long as it had responded to them first (Johnson, Slaughter & Carey, 1998). So when you add a trip, Runa should have something for it soon after, without being asked.
- **It moves by itself.** A single dot looks alive when it changes speed and direction with nothing pushing it (Tremoulet & Feldman, 2000). A hint that arrives, and a sun that moves, do that. A little goes a long way.
- **You can tell it's there.** With 18 programmers, an AI that spoke first beat one that waited to be asked, but it also broke their flow. Showing that it was there, and what it was looking at, cut that down (Pu et al., 2025). For Runa, that could be one quiet sign that it has read your week. How that looks is the owner's.
- **It remembers.** It doesn't ask twice, and it follows up on what you added. That's our own reasoning. We haven't looked for a study.

**The risk:** the more alive something seems, the more people expect of it, and the harder a mistake lands (Khadpe et al., 2020, for chatbots). So being right comes first.

## Feeling like it knows you

**The owner:** "It's about AI making the app come alive. Like, that's the whole point of the AI... it really feels like it knows you, and it doesn't feel like a chatbot."

- **What "knows you" is made of:** in research on close relationships, people feel close to someone who seems to understand them, takes them seriously and looks out for them. It's called perceived responsiveness (Reis, Clark & Holmes, 2004).
- **Being remembered counts.** Being remembered tells you that you matter to someone, and being forgotten tells you that you don't (Ray et al., 2019). Both of these are about people, so for an app they're ideas to test.
- **What turns it creepy:** mostly not knowing where it got something. That comes from research on ads. So Runa uses only what you put in or connected, and says which.
- **It isn't only the AI.** What the owner liked about Sunflower was also the sounds, the small movements, and lines that "felt like somebody wrote every single one." Sunflower also has an assistant you type to, called Sunny. That part we're leaving out.

### Ideas to think over

Nothing here is decided. None of it is being built.

| Idea | What it could be like | Needs AI? |
|---|---|---|
| **It answers when you add something** | You add "Miami, Friday". A moment later, under it: "You leave for Miami on Friday. Thursday is full, so Wednesday evening is a good time to pack." | Yes, past trips and birthdays |
| **It notices what only someone who read the whole week would** | "Tonight is your first free evening since Sunday." "The wedding is the same week as your move, so this weekend is a good time to get the present." | Sums for the first, AI for the second |
| **It remembers last time** | "You're going to Miami on Friday. Want to start from your Boston list?" Only from your own lists in Runa | Yes |
| **It knows when to leave you alone** | On a heavy day Today gets shorter, and hints wait until evening | No |
| **It looks out for you after** | "You land late on Sunday. Nothing is planned on Monday until noon." No question, nothing to answer | A little |
| **The picture knows what day it is** | The night before a flight, a small light crosses the sky. On a birthday, a window is lit. The owner's to draw | No |
| **A page for the week ahead** | On the evening before your week starts, a few lines like an almanac entry, about your week and nobody else's | Yes |
| **You see it notice** | A new hint arrives with one small movement in the picture, not a badge | No |

**Claude's pick to try first:** answering when you add something. It's the closest to the study with the babies, it happens while you're looking, and it can't interrupt you.

**While the owner lives with build 36:** write down each time a good friend would have said something and Runa didn't. That's a diary study, a standard way to find out what people need in real life, and it's better than guessing here.

## What the owner said next (Dec 26), and what it means

Proposals, unless it says the owner decided.

### Say it so it makes sense

**The owner:** "The last thing you want is somebody to open the app and they're like, Thursday's packed. Like, what does that mean?... We need to be able to connect those statements together."

They were right about the samples here, and they've been rewritten. "Thursday's packed. Wednesday's your night to pack" used one word for two things, and left the reader to work out how the sentences fit.

- **The research:** people take in something new by hooking it onto something they already know (Haviland & Clark, 1974; Clark & Haviland, 1977). So start with what they know, then say what's new.
- **The shape of a hint:** what's coming, why it matters, what you could do. "You leave for Miami on Friday. Thursday is full, so Wednesday evening is a good time to pack."
- **Joined with a "so" or a "because".** Short is good. Missing the link isn't.
- **Next to what it's about.** A hint about Miami sits by Miami, so the eye makes the connection too.
- The owner's friend goes over the final words.

### What Runa should remember

**The owner:** "Remembering things that it needs to remember, and not just random things or everything."

- **The research:** people using AI that remembers want to see what it kept and have a say in it (Jones et al., 2025; a 2026 study of ChatGPT's memory). In another study people often couldn't tell which memory an answer came from.
- **The test:** would it change what Runa does for you next time? If not, it isn't kept. This is value of information, from the owner's November notes (Howard, 1966).

| Keep | Don't keep |
|---|---|
| What you put on a trip's list | Who you went with |
| That you skip gift ideas for coworkers | Why |
| The part of the day you get things done in | How you seemed that week |

- **Shown when it's used:** "from your Boston list".
- **One page with all of it,** where you can delete any line.

### Speaking first without being annoying

**The owner:** "I don't think it needs to be sending 10 notifications a day... We don't want them constantly checking the app."

- **The research:** 237 people got their phone's notifications as usual, in batches, or not at all. Three set times a day left people less stressed and more in control. Getting none made them worry about what they were missing (Fitz et al., 2019).
- **Today:** a morning note on days with something to do, an evening summary, and a reminder before a block you planned. All optional.
- **Proposed:** hints ride inside the morning note and the evening summary. They don't get notifications of their own. The one exception is something that can't wait until the next one, at most once in a day. Nothing to say means nothing sent.

### Helpful, or knows too much

**The owner:** "You have to find a balance between it feeling weird to know too much information and it connecting things the right way."

- **The research, from ads:** people pull back when they find out information was collected without them knowing (Aguirre et al., 2015). It's less about how much is known than whether they can tell where it came from.
- **The rule: connect things from your own calendar, never guess the story behind them.** You'd know right away how Runa knew.

| Fine | Too much |
|---|---|
| "You're in Miami Friday to Sunday, and Sam's wedding is on Saturday. Do you need to pack something to wear to it?" | "Excited to see Sam get married?" |
| "Sam's wedding is in two weeks. Do you want to add a present?" Once | A list of ten wedding ideas |

### Flights

**The owner:** "That's going to be half of the way we figure out if someone's traveling."

And the same day: "how are we gonna offer someone travel advice or preparation for travel if we don't even know that they're traveling?" **Decided: Runa looks for anything that means a trip.** Built Dec 26, not in a build yet.

Runa reads the calendar, not the ticket. If a trip shows in the phone's Calendar app, Runa can see it. What it knows now:

| Sign | Like |
|---|---|
| Flights | "AA 1234 MCO to MIA", "JetBlue: Orlando to New York", "Atlanta flight 7am". Over 200 airports, by city |
| Buses and trains | "Greyhound to Atlanta", "FlixBus: Orlando → Miami", "Amtrak 92" |
| Long drives | "Drive to Savannah", once there's a drive back on another day |
| Somewhere to stay | "Stay at Hampton Inn Miami", "Airbnb check-in" |

**How well it does, on made-up titles:** before, 6 of the first 15 came out right. On 20 it had never seen, the new version found 14, with no false alarms on 30 that only look like travel ("Delta interview", "DEN - MIA"). The misses were then fixed. Real calendars will have others, so what it misses gets written down.

**What it still can't see:** a ticket that's only in someone's email or Wallet. Gmail can put flights on a Google calendar by itself, and the iPhone offers to add ones it finds in Mail, but plenty of tickets never get there. Three ways in, smallest first:

1. **Ask.** A few clear days in a row with nothing on them: "Are you going anywhere?" Weak, because it's a guess.
2. **Send it to Runa.** Share the confirmation or a screenshot, the way you'd share a photo, and Runa reads that one ticket on the phone. Nothing else in the inbox is touched. **Claude's pick.**
3. **Read the email.** Catches the most and asks for the most trust. It would be its own yes, later.

### A trip, from start to finish

**The owner:** "Maybe that could be what Runway is... This is what you did last time. Do you want to add anything else?... Something that takes the burden off of them."

Everything above meets in one flow:

1. **Runa sees the trip** on the calendar.
2. **It offers a start.** "You leave for Miami on Friday. Want to start from your Boston list?" The first time, it's a short basic list.
3. **You add what's different.** Picking from a list is easier than remembering one, an old rule in interface design: recognition rather than recall (Nielsen, 1994).
4. **It finds the time.** Wednesday evening, because Thursday is full.
5. **You pack from a live list** on the Lock Screen: "6 of 11", ticking as you go.
6. **It keeps the list** for next time.

- **Little of this needs AI.** The list, the memory and the time are code. AI helps with step 1, and with step 3 when a wedding means something to wear.
- **What it changes:** a to-do is a name and one line today (Dec 23). A trip would need a list inside it. The owner's call.
- **This is Runway now (the owner decided, Dec 26):** the run-up to one big thing. Below.

### Runway: the run-up to one big thing

![A drawing of Runway for a trip: Runa brings it up, works back from Friday, and the packing list is on the Lock Screen](runway-idea.png)

A drawing, made before it was built. The trip is made up. **Built Dec 26,** for the build after 36.

| | Trip | Interview | Wedding or party |
|---|---|---|---|
| **Runa sees** | A flight, bus, hotel or days away | "Interview" on the calendar | A wedding, birthday or gift swap |
| **Before** | Pack | An hour to prepare | Get a present |
| **To take** | Last trip's list, plus what's different | Your own list | Your own list |
| **Time** | Works back from when you leave | Works back from the interview | While shops are open |

- **It works back from the day.** Planning from the finish back to now left people more motivated and less pressed for time than planning forward, for complicated goals (Park, Lu & Hedgcock, 2017).
- **Two or three steps, not ten.** A trip shouldn't turn into a project.
- **You can start one yourself** from any event: "Get ready for this".
- **An exam counts as something to make time for.** What to study stays out of Runa.
- **What Runway does today** stays on To-dos as a plain button, "Find times for these".
- **No AI needed to start.** In the owner's own build, Gemini adds what's easy to forget for that one event, like a ride to the airport.

### A quick list, for right now

![A drawing of a quick list: said in one go, kept as one list, ticked off on the Lock Screen](quick-list-idea.png)

**The owner:** "You just never know when you'll need to write a list down and try to do some things."

- **Built Dec 26,** for the build after 36.
- **The same list as packing, without the planning.** Built once, used twice.
- **You say it in one go.** When it sounds like one list ("for the party: ice, plates, candles"), Runa offers **Make a list** first. **Add as 5 to-dos instead** is right under it, for when it isn't.
- **On the Lock Screen until you're done,** then gone.
- **Its own name.** "List" is enough. Runway is for something coming.
- **To be fair about it:** Apple's Reminders sorts groceries by aisle, free. Runa's list has to win on speed: one tap, say it, go.

### New iPhone features

**The owner:** "We need to take advantage of all that stuff."

Yes, where the feature fits a job Runa already has. Using one because it's there is how apps get cluttered.

| Feature | The job | Now |
|---|---|---|
| **Live list on the Lock Screen and Dynamic Island** | Packing, groceries: things with a start and an end. Apple's own rule is that, and under 8 hours. Ticking off right there is allowed | Built Dec 26, still to try on a real phone |
| **Tick off from the widget** | Finishing something without opening the app | Not built |
| **Control Center button** | Say something to Runa from anywhere | Not built |
| **Siri and the Action button** | Add, ask what's next | Built, still to try on a real phone |

### What Sunflower gets right

**The owner:** "It just gives you an overview of the most important things... it's not overload." And on privacy, "I believe them."

- **When you open it, it has already done the reading.** For Runa: the first line on Today says what matters most right now, and why.
- **It says what it does with your data, plainly, and nothing in the app makes you doubt it.**

## Where AI should go, and where it shouldn't

The rule: it goes anywhere it beats what we have, and we check that it does.

| Part of Runa | Now | With AI |
|---|---|---|
| **Hints for what's coming** | Rules for trips, birthdays and interviews | Any kind of event. **The biggest gain, so first** |
| **When to say it** | Mostly when you open the app | The best moment for that hint |
| **What goes together** | Nothing | "You're out near the shop on Thursday" kinds of links, from the calendar only |
| **To-dos too vague to start** | Nothing | A first step for "taxes" or "the garage". Never for schoolwork or writing |
| **Voice** | The AI decides what you meant, code checks you said it | One question when it doesn't make sense, in the owner's build first. The hearing is the weak part |
| **Private events and deadlines** | AI and rules together | Keep |
| **Free time, hours, whether a day is heavy** | Arithmetic | **No AI.** It has to be exactly right, and sums already are |
| **What Runa sounds like** | Written by a person | **Stays that way.** The AI picks what to bring up. The words around it are ours |

## What has to be decided

**To think before you ask, Runa has to read your week without a tap each time.** Today nothing goes to Gemini until you press Ask. This would be one clear yes when you turn it on, a page that always shows what was sent, private things still left out, and off in one tap. **The owner decides.** For everyone else the plan is still Apple's private cloud.

**Tried first in the owner's own build (Dec 26):** one switch, "Let Gemini help as I go". It covers what you say and the big things coming up, not the whole week.

## How we'll know it works

1. **On paper.** The test weeks in `Design/Instructions.md`: good, obvious, wrong, missed, rightly quiet.
2. **On the owner's phone.** What gets added, what gets skipped, and what was truly forgotten.
3. **With testers.** At least 6 in 10 say it brought up something they'd forgotten.
4. **As a study.** The question: *does a quiet helper that speaks first help people do more of what they'd have forgotten than one that waits to be asked, without feeling like an interruption?* Half the time Runa speaks first, half the time it waits. There's a method made for this, the micro-randomized trial, where a coin toss at each moment decides what happens. We'd toss for *when* or *how*, never to hold back something that matters.

## Sources

Links were checked through search. We've read summaries of most of these, not the full papers, so read the paper before quoting numbers in an interview.

- Adamczyk, P. D., & Bailey, B. P. (2004). If not now, when? CHI.
- Aguirre, E., et al. (2015). [Unraveling the personalization paradox](https://openaccess.city.ac.uk/id/eprint/15747/1/AGUIRRE%20et%20al%20%202015%20%282%29.pdf). *Journal of Retailing*.
- Amershi, S., et al. (2019). [Guidelines for human-AI interaction](https://www.microsoft.com/en-us/research/articles/guidelines-for-human-ai-interaction-eighteen-best-practices-for-human-centered-ai-design/). CHI.
- Apple. [Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities), Human Interface Guidelines.
- Clark, H. H., & Haviland, S. E. (1977). [Comprehension and the given-new contract](https://web.stanford.edu/~clark/1970s/Clark,%20H.H.%20_%20Haviland,%20S.E.%20_Comprehension%20and%20the%20given-new%20contract_%201977.pdf). It builds on Haviland & Clark (1974), *Journal of Verbal Learning and Verbal Behavior, 13*, 512–521.
- Fitz, N., et al. (2019). [Batching smartphone notifications can improve well-being](https://scholars.duke.edu/publication/1402953). *Computers in Human Behavior, 101*, 84–94.
- Horvitz, E. (1999). [Principles of mixed-initiative user interfaces](https://erichorvitz.com/uiact.htm). CHI.
- Johnson, S., Slaughter, V., & Carey, S. (1998). [Whose gaze will infants follow?](https://www.harvardlds.org/wp-content/uploads/2018/05/Johnson-Whose-gaze-would-infants-follow-The-elicitation-of-gaze-following-in-12-month-olds.pdf) *Developmental Science, 1*(2), 233–238.
- Jones, B., et al. (2025). [Users' expectations and practices with agent memory](https://younghokim.net/files/papers/jones-agent-memory-chi25lbw.pdf). CHI, late-breaking work. The other two: [ChatGPT's memory](https://dl.acm.org/doi/10.1145/3772318.3791635) (read through a paper that cites it) and [telling which memory was used](https://dl.acm.org/doi/10.1145/3841580.3841621).
- Khadpe, P., et al. (2020). Conceptual metaphors impact perceptions of human-AI collaboration. CSCW.
- Lu, Y., et al. (2024). [Proactive Agent](https://arxiv.org/pdf/2410.12361). The numbers come from [PRISM's slides](https://iclr.cc/media/iclr-2026/Slides/10007161.pdf), ICLR 2026.
- Nahum-Shani, I., et al. (2018). [Just-in-time adaptive interventions in mobile health](https://academic.oup.com/abm/article/52/6/446/4733473). *Annals of Behavioral Medicine, 52*(6), 446–462.
- Ray, D. G., et al. (2019). [On being forgotten](https://abdn.elsevierpure.com/en/publications/on-being-forgotten-memory-and-forgetting-serve-as-signals-of-inte/). *Journal of Personality and Social Psychology, 116*(2).
- Reis, H. T., Clark, M. S., & Holmes, J. G. (2004). Perceived partner responsiveness as an organizing construct. Read through [later work that uses it](https://journals.sagepub.com/doi/10.1177/0146167221993349).
- Nielsen, J. (1994). Ten usability heuristics.
- Park, J., Lu, F.-C., & Hedgcock, W. M. (2017). [Relative effects of forward and backward planning on goal pursuit](https://experts.umn.edu/en/publications/relative-effects-of-forward-and-backward-planning-on-goal-pursuit/). *Psychological Science, 28*, 1620–1630.
- Pu, K., et al. (2025). [Assistance or disruption?](https://arxiv.org/abs/2502.18658v3) CHI.
- Tremoulet, P. D., & Feldman, J. (2000). [Perception of animacy from the motion of a single object](https://journals.sagepub.com/doi/10.1068/p3101). *Perception, 29*(8), 943–951.
