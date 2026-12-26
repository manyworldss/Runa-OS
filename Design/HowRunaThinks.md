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
- **Our own numbers say both together win.** On 70 made-up voice lists, the rules alone got 45, the AI alone got 24, and the AI checked by the rules got 65 (`Design/Instructions.md`).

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
| **It answers when you add something** | You add "Miami, Friday". A moment later, under it: "Thursday's packed. Wednesday's your night to pack." | Yes, past trips and birthdays |
| **It notices what only someone who read the whole week would** | "First free evening since Sunday." "The wedding's the same week as the move. Worth getting the present now." | Sums for the first, AI for the second |
| **It remembers last time** | "Last trip, you added a charger the morning you left. Put it on the list now?" Only from your own to-dos in Runa | Yes |
| **It knows when to leave you alone** | On a heavy day Today gets shorter, and hints wait until evening | No |
| **It looks out for you after** | You land Sunday night: "Monday's clear until noon." No question, nothing to answer | A little |
| **The picture knows what day it is** | The night before a flight, a small light crosses the sky. On a birthday, a window is lit. The owner's to draw | No |
| **A page for the week ahead** | On the evening before your week starts, a few lines like an almanac entry, about your week and nobody else's | Yes |
| **You see it notice** | A new hint arrives with one small movement in the picture, not a badge | No |

**Claude's pick to try first:** answering when you add something. It's the closest to the study with the babies, it happens while you're looking, and it can't interrupt you.

**While the owner lives with build 36:** write down each time a good friend would have said something and Runa didn't. That's a diary study, a standard way to find out what people need in real life, and it's better than guessing here.

## Where AI should go, and where it shouldn't

The rule: it goes anywhere it beats what we have, and we check that it does.

| Part of Runa | Now | With AI |
|---|---|---|
| **Hints for what's coming** | Rules for trips, birthdays and interviews | Any kind of event. **The biggest gain, so first** |
| **When to say it** | Mostly when you open the app | The best moment for that hint |
| **What goes together** | Nothing | "You're out near the shop on Thursday" kinds of links, from the calendar only |
| **To-dos too vague to start** | Nothing | A first step for "taxes" or "the garage". Never for schoolwork or writing |
| **Voice** | AI and rules together | Keep going. The hearing is the weak part |
| **Private events and deadlines** | AI and rules together | Keep |
| **Free time, hours, whether a day is heavy** | Arithmetic | **No AI.** It has to be exactly right, and sums already are |
| **What Runa sounds like** | Written by a person | **Stays that way.** The AI picks what to bring up. The words around it are ours |

## What has to be decided

**To think before you ask, Runa has to read your week without a tap each time.** Today nothing goes to Gemini until you press Ask. This would be one clear yes when you turn it on, a page that always shows what was sent, private things still left out, and off in one tap. **The owner decides.** For everyone else the plan is still Apple's private cloud.

## How we'll know it works

1. **On paper.** The test weeks in `Design/Instructions.md`: good, obvious, wrong, missed, rightly quiet.
2. **On the owner's phone.** What gets added, what gets skipped, and what was truly forgotten.
3. **With testers.** At least 6 in 10 say it brought up something they'd forgotten.
4. **As a study.** The question: *does a quiet helper that speaks first help people do more of what they'd have forgotten than one that waits to be asked, without feeling like an interruption?* Half the time Runa speaks first, half the time it waits. There's a method made for this, the micro-randomized trial, where a coin toss at each moment decides what happens. We'd toss for *when* or *how*, never to hold back something that matters.

## Sources

Links were checked through search. We've read summaries of most of these, not the full papers, so read the paper before quoting numbers in an interview.

- Adamczyk, P. D., & Bailey, B. P. (2004). If not now, when? CHI.
- Amershi, S., et al. (2019). [Guidelines for human-AI interaction](https://www.microsoft.com/en-us/research/articles/guidelines-for-human-ai-interaction-eighteen-best-practices-for-human-centered-ai-design/). CHI.
- Horvitz, E. (1999). [Principles of mixed-initiative user interfaces](https://erichorvitz.com/uiact.htm). CHI.
- Johnson, S., Slaughter, V., & Carey, S. (1998). [Whose gaze will infants follow?](https://www.harvardlds.org/wp-content/uploads/2018/05/Johnson-Whose-gaze-would-infants-follow-The-elicitation-of-gaze-following-in-12-month-olds.pdf) *Developmental Science, 1*(2), 233–238.
- Khadpe, P., et al. (2020). Conceptual metaphors impact perceptions of human-AI collaboration. CSCW.
- Lu, Y., et al. (2024). [Proactive Agent](https://arxiv.org/pdf/2410.12361). The numbers come from [PRISM's slides](https://iclr.cc/media/iclr-2026/Slides/10007161.pdf), ICLR 2026.
- Nahum-Shani, I., et al. (2018). [Just-in-time adaptive interventions in mobile health](https://academic.oup.com/abm/article/52/6/446/4733473). *Annals of Behavioral Medicine, 52*(6), 446–462.
- Ray, D. G., et al. (2019). [On being forgotten](https://abdn.elsevierpure.com/en/publications/on-being-forgotten-memory-and-forgetting-serve-as-signals-of-inte/). *Journal of Personality and Social Psychology, 116*(2).
- Reis, H. T., Clark, M. S., & Holmes, J. G. (2004). Perceived partner responsiveness as an organizing construct. Read through [later work that uses it](https://journals.sagepub.com/doi/10.1177/0146167221993349).
- Pu, K., et al. (2025). [Assistance or disruption?](https://arxiv.org/abs/2502.18658v3) CHI.
- Tremoulet, P. D., & Feldman, J. (2000). [Perception of animacy from the motion of a single object](https://journals.sagepub.com/doi/10.1068/p3101). *Perception, 29*(8), 943–951.
