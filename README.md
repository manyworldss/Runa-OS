# Runa

**Runa finds time for what you need to do, around what's already on your calendar.**

An iPhone and Mac app built with SwiftUI. It reads your calendar, shows how full each day really is, and suggests where open to-dos fit. Nothing goes on your calendar until you tap.

- **App Store:** Runa: Day Planner ("Built on how attention works")
- **Platforms:** iOS 17+, macOS 14+ (on-device only, no cloud backend)
- **Status:** TestFlight

---

## What it does

### Today
- **Your day, drawn.** An instrument card across the top of Today in the form you pick in setup or Settings:
  - **Arc** (default): equal-length radial ticks across your waking day, concentric dots on hard events, solid accent ticks on planned focus blocks, a coaxial dot for now, and open time remaining inside.
  - **Ring:** a 24-hour radial-tick dial with noon at the top and open time left in the centre.
  - **Bar:** a fine-ticked horizontal ruler with adaptive hour marks.
  - **Line:** Runa's original breathing loop line.
  Touch and slide along any form to inspect events and free stretches.
- **Calm 2-beat summary.** An airy hero card shows your load level (`light`, `steady`, or `heavy`), one plain sentence, data-backed lenses (`Day`, `Open`, `To-dos`, `Week`), and a live `EVENTS` / `OPEN` / `TO-DOS` strip. Full day facts and events sit behind **Breakdown ↗**.
- **Next step.** Directly below the hero card, one concrete suggestion ("Put 'Essay' in 2–3:45 PM?") with **Plan it**, **Pick time**, or **Skip**.
- **Widgets & hidden events.** Home Screen and Lock Screen widgets mirror your day form without showing event names. Long-press any shared or irrelevant event to hide it from load without touching your calendar.

### To-dos & quick add
- **To-do or event.** Tap `+` in the floating bottom dock to open the quick-add overlay without losing your place. Type naturally ("essay due fri" or "dentist thu 3pm"); Runa distinguishes to-dos from set events, and one tap flips them. Set events open Apple's native event editor.
- **On-device voice lists.** Tap the mic to speak several to-dos at once; an accent orb buds a bead for each item it hears and splits them for review when you stop. Pasted multi-item lines split the same way.
- **Smart placement & TIGHT tagging.** Hard to-dos get your roomiest free stretch; easy ones take the shortest gap they fit. Any to-do with less than 2× its needed free time before its due date is tagged **TIGHT** and sorted first.
- **Undo everywhere.** Adding, deleting, completing, and placing on your calendar all undo cleanly. Checking off a to-do automatically clears related deadline alerts and offers to free up its upcoming focus block.

### Week
- **By time:** a 7-day load strip over a full-width day grid. Tap free time to place a to-do, tap meetings to inspect the day, or drag your own focus blocks to a new slot with a live overlap note.
- **By task:** open to-dos grouped by due window (`Today`, `This week`, `Later`) with one-tap **Plan it** or minute-level **Pick…**.
- **Worth knowing & Coming up:** compares the next 7–14 days against your last 4 weeks to flag heavy weeks, tight deadlines, long breakless stretches, and short nights. Every item can be acted on or dismissed (**Got it** / **Done**); dismissing the same kind 3 times in 2 weeks asks whether to mute it.
- **Looking back:** surfaced on Sundays (and available on demand), showing planned vs. unplanned follow-through and which event types you rate as hard.

### Looks, accents & notifications
- **Seven looks, fifteen accents.** Flagship **Slate** pairs `#F1F2F4` / `#FFFFFF` day surfaces and `#0A0B0D` / `#16181C` night surfaces with neutral Liquid Glass floating navigation chrome (automatic solid fallbacks for Reduce Transparency and Increase Contrast). Six quiet matte looks (**Soft**, **Graphite**, **Steel**, **Volt**, **Carbon**, **Clay**) keep zero glass. One solid accent colour marks only "now" and active choices, including pure monochrome **Slate** (`#181A1F` / `#E2E5EB`). Every look × accent × Day/Night pair is contrast-tested in `PaletteTests` (text ≥ 7:1, muted & accents ≥ 4.5:1).
- **Optional notifications:** at most one evening summary and one morning note (only when something is due or planned), refreshed in the background. Calendar event names are never shown on the lock screen.

---

## Privacy & on-device intelligence

- **Calendar stays on device.** Read through Apple's EventKit (iCloud, Google, Exchange/Outlook) and never uploaded. Runa writes to your calendar only when you tap.
- **Personal iCloud only.** To-dos, ratings, and preferences sync via your private CloudKit database; nobody else can read them.
- **Apple Intelligence (optional, on-device only).** When available, Apple's on-device model handles three narrow jobs: classifying private/deadline/medicine titles, parsing casual to-do text rules missed, and phrasing the card's one-line summary (verified against real facts before display). Rules compute every number, insight, and suggested time. Anything model-assisted shows **✦** and can be corrected in one tap. There is no cloud model fallback.
- **Private appointments & medicine.** Health and personal appointments count as busy time but are never named, asked about, or learned from. Medicine reminders (≤ 1h) take zero busy time, are never drawn or moved, and never trigger reminders.

---

## How it's designed & how it scores

Runa is an HCI research project built around calm, mixed-initiative planning:

- **Suggest, don't act silently:** Runa proposes times; you approve with a tap (Parasuraman, Sheridan & Wickens, 2000).
- **Planning reduces cognitive drag:** deciding *when* raises follow-through (Gollwitzer, 1999) and quiets intrusive task reminders (Masicampo & Baumeister, 2011).
- **Undo over confirmation dialogs:** reversible actions beat "Are you sure?" prompts (Norman, 2013).
- **Calm by default:** no streaks, badges, or traffic-light alarms; one solid accent creates pre-attentive pop-out for now and selection (Weiser & Brown, 1996; Treisman & Gelade, 1980).
- **Honest baselines & inspectable AI:** Runa states when cut-offs are general vs. tuned to you (Lee & See, 2004), remembers dismissals, and lets you fix any model tag (Amershi et al., 2019; Dietvorst et al., 2015).

### Load, learning & When Runa asks
- **Daily load:** booked time plus each open to-do's daily share divided by waking hours (Hendy, Liao & Milgram, 1997), plus small switching costs for back-to-back events and short gaps (Mark et al., 2008; Monsell, 2003). Easy counts 0.7×, medium 1×, hard 1.3×; to-do estimates add 25% for the planning fallacy (Buehler et al., 1994).
- **Personal cut-offs:** optional 1–5 evening check-ins shift your `light` / `steady` / `heavy` thresholds on-device once busier days consistently feel heavier (Paas, 1992).
- **When Runa asks:** Runa asks how hard an unrated event is at most once a day, and *only* if your answer would actually change a day's load level this week (value of information; Howard, 1966; Blackwell, 1951; Horvitz, 1999). Private events are never asked about.

<details>
<summary><strong>Starting thresholds & scoring table</strong></summary>

These starting values are tested and tuned during TestFlight rounds:

| Rule | Starting value |
|---|---|
| Light / steady / heavy | `< 0.40` / `0.40–0.64` / `≥ 0.65` (until tuned to you) |
| Switching cost | `+0.03` per back-to-back pair, `+0.02` per gap `< 30m` (max 5 each) |
| To-do time padding | `+25%` |
| Heavier / lighter week | `1.25×` / `0.70×` median of last 4 weeks (requires ≥ 3 weeks with ≥ 2h booked) |
| Coming up crunch | `1.3×` usual week and `+4h` over, or `3+` items due |
| No-break stretch | `≥ 3h` across `2+` events with gaps `≤ 10m` |
| Packed / busy / light part | `70%` / `40%` / `10%` booked |
| TIGHT to-do | free time before due `< 2×` time needed |
| Placement preference | hard → roomiest stretch; easy → shortest fitting gap; medium → first fit |
| Focus block length | padded to-do time rounded up to 15m (max `2h` per block) |

</details>

<details>
<summary><strong>Research references</strong></summary>

- Adamczyk, P. D., & Bailey, B. P. (2004). If not now, when? The effects of interruption at different moments within task execution. *CHI 2004*.
- Amershi, S., et al. (2019). Guidelines for human-AI interaction. *CHI 2019*.
- Ancker, J. S., et al. (2017). Effects of workload, work complexity, and repeated alerts on alert fatigue in a clinical decision support system. *BMC Medical Informatics and Decision Making, 17*, 36.
- Blackwell, D. (1951). Comparison of experiments. *Proceedings of the Second Berkeley Symposium on Mathematical Statistics and Probability*, 93–102.
- Blackwell, D. (1953). Equivalent comparisons of experiments. *Annals of Mathematical Statistics, 24*(2), 265–272.
- Buehler, R., Griffin, D., & Ross, M. (1994). Exploring the "planning fallacy": Why people underestimate their task completion times. *Journal of Personality and Social Psychology, 67*(3), 366–381.
- Carroll, J. M. (1990). *The Nurnberg Funnel: Designing Minimalist Instruction for Practical Computer Skill*. MIT Press.
- Cleveland, W. S., & McGill, R. (1984). Graphical perception: Theory, experimentation, and application to the development of graphical methods. *JASA, 79*(387), 531–554.
- Deci, E. L., Koestner, R., & Ryan, R. M. (1999). A meta-analytic review of experiments examining the effects of extrinsic rewards on intrinsic motivation. *Psychological Bulletin, 125*(6), 627–668.
- Dietvorst, B. J., Simmons, J. P., & Massey, C. (2015). Algorithm aversion: People erroneously avoid algorithms after seeing them err. *JEP: General, 144*(1), 114–126.
- Endsley, M. R. (1995). Toward a theory of situation awareness in dynamic systems. *Human Factors, 37*(1), 32–64.
- Gollwitzer, P. M. (1999). Implementation intentions: Strong effects of simple plans. *American Psychologist, 54*(7), 493–503.
- Hendy, K. C., Liao, J., & Milgram, P. (1997). Combining time and intensity effects in assessing operator information-processing load. *Human Factors, 39*(1), 30–47.
- Horvitz, E. (1999). Principles of mixed-initiative user interfaces. *CHI 1999*.
- Howard, R. A. (1966). Information value theory. *IEEE Transactions on Systems Science and Cybernetics, 2*(1), 22–26.
- Lee, J. D., & See, K. A. (2004). Trust in automation: Designing for appropriate reliance. *Human Factors, 46*(1), 50–80.
- Marathe, S., & Sundar, S. S. (2011). What drives customization? Control or identity? *CHI 2011*, 781–790.
- Mark, G., Gudith, D., & Klocke, U. (2008). The cost of interrupted work: More speed and stress. *CHI 2008*.
- Masicampo, E. J., & Baumeister, R. F. (2011). Consider it done! Plan making can eliminate the cognitive effects of unfulfilled goals. *Journal of Personality and Social Psychology, 101*(4), 667–683.
- Meijman, T. F., & Mulder, G. (1998). Psychological aspects of workload. In *Handbook of Work and Organizational Psychology, Vol. 2*, 5–33.
- Monsell, S. (2003). Task switching. *Trends in Cognitive Sciences, 7*(3), 134–140.
- Nielsen, J. (1993). *Usability Engineering* (ch. 5). Academic Press.
- Norman, D. A. (2013). *The Design of Everyday Things* (Revised ed.). Basic Books.
- Paas, F. G. W. C. (1992). Training strategies for attaining transfer of problem-solving skill in statistics: A cognitive-load approach. *Journal of Educational Psychology, 84*(4), 429–434.
- Parasuraman, R., Sheridan, T. B., & Wickens, C. D. (2000). A model for types and levels of human interaction with automation. *IEEE Trans. SMC Part A, 30*(3), 286–297.
- Reeves, B., & Nass, C. (1996). *The Media Equation*. Cambridge University Press.
- Tractinsky, N., Katz, A. S., & Ikar, D. (2000). What is beautiful is usable. *Interacting with Computers, 13*(2), 127–145.
- Treisman, A. M., & Gelade, G. (1980). A feature-integration theory of attention. *Cognitive Psychology, 12*(1), 97–136.
- Weiser, M., & Brown, J. S. (1996). Designing calm technology. *PowerGrid Journal, 1*(1).

</details>

---

## For developers

### Layout

| Path | Contents |
|---|---|
| `Sources/RunaCore/` | Pure Swift scheduling, load, insights, `DayArc`, `HeroCardData`, `WorthAsking`, quick add (zero SwiftUI) |
| `App/` | iPhone & Mac SwiftUI views, EventKit, on-device Foundation Models, SwiftData, background refresh |
| `Shared/` | Palette tokens (`Palette.swift`) and widget snapshot shared across app, widget, and tests |
| `Widgets/` | Home Screen & Lock Screen widget views |
| `Tests/RunaCoreTests/` | Core logic, contrast matrix (`PaletteTests`), and widget snapshot tests |
| `Tools/RunaAudit/` | Prints every sentence Runa generates across 28 realistic days |
| `Runa/` | Xcode project (`Runa.xcodeproj`, synchronized folders) |
| `Design/` & `Testing/` | Voice guide, icon sources, build log, and test plans |

### Setup & testing

1. Open `Runa/Runa.xcodeproj` and set your Apple Developer team.
2. Under **Signing & Capabilities**, enable **iCloud → CloudKit** (`iCloud.com.runaOS.Runa`), **Push Notifications**, and **Background Modes → Background fetch** (iPhone) / **Remote notifications** (Mac).
3. Run on Mac or iPhone (`⌘R`). App Group `group.com.runaOS.Runa` is preconfigured for widgets.
4. Run core tests and copy audit from the repo root:
   ```bash
   swift test
   swift run RunaAudit
   ```

### Before each TestFlight build

TestFlight uses CloudKit's **production** schema. Whenever you add or change a synced SwiftData `@Model`:

1. Register it in `RunaApp.syncedModels` (every property needs a default; production fields can never be removed or renamed).
2. Run a debug build on a connected device to push the schema to Development:
   ```bash
   xcrun devicectl device process launch --device <UDID> --terminate-existing --console com.runaOS.Runa -- -initializeCloudKitSchema YES
   ```
3. In the [CloudKit Console](https://icloud.developer.apple.com): **Development → Deploy Schema Changes**.

### Troubleshooting
- **Actor isolation errors:** keep **Default Actor Isolation** set to `nonisolated` (SwiftData CloudKit sync conflicts with default `MainActor`).
- **"iCloud sync is off":** check that the CloudKit container is ticked under Signing & Capabilities.
- **No calendar prompt on Mac:** enable Runa in **System Settings → Privacy & Security → Calendars** and relaunch.

---

## Typography

Bundled under the SIL Open Font License 1.1 in `Runa/Runa/Fonts`: **Inter** (Rasmus Andersson) for prose and UI, and **Martian Mono** (Evil Martians) for times and numbers.
