# Enhancement research

What FlowState could add next, ranked, with the evidence. Nothing here is accepted scope: each item
needs Akshat's pick and, for a screen, a mockup. Once decided, move an item to
[features.md](../features.md) or to Not recommended here. Study numbers come from paper abstracts
or the linked pages, Nov 2026.

Effort: **S** under a day, **M** one build, **L** several builds. **Now** needs no Watch.

## Recommended order

| # | Item | Why | Effort | Needs |
|---|---|---|---|---|
| 12 | Daily tags with honest effects | alcohol, caffeine, late meal, sick | M | Watch for effects |
| 14 | Mood | readable from Health, cheap | S | Watch |
| 15 | iOS 27: Apple's RMSSD and zones | may replace our own beat-to-beat work | M | iOS 27, Xcode 27 |
| 16 | Widgets, Live Activity rest timer | daily convenience | M–L | signing probe |
| 23 | Week plan, runs sent to the Watch | one answer to "what today?" | L | partly Watch |
| 26 | Keep-it-off mode | the months after a cut | S–M | after a cut |

Recommended next: 12 once real nights fill in; 26 after a cut. 8–11 and 14's daylight are built (0.29, picks 1B, 2B,
3A+B, 4A+B, 5B in [mockups/watch.html](../mockups/watch.html)); they need the Watch's real nights to check. Items 4 and 5 (drop sets, supersets, small-lift
rest; a meal to fill in, USDA foods, label scan), 7, 13, 22 and 24 (Fitness page, weekly review and rest
mode, short session, reminders that log), 25 (smart scale weights; a day's first reading counts)
and 27–31 (goal check-in, swap and notes, waist to height, a gentle way back, Face ID lock and CSV
export) are built ([features.md](../features.md)).

## Proposed next (Dec 2026)

From a review of every screen in run 87 and the Watch types still unread. A1–A4 and B1–B3 were mocked
up in [mockups/polish.html](../mockups/polish.html) and built in 0.30.0 (picks 1A, 2B, 3A, 4B, 5, 6B,
7A; see design.md). B2 compares with your own usual range: Apple publishes no elevated threshold.
B4, B5 and C stay proposals.

**A. Polish, no new data** (built).
- A1 Touch a chart to read it (a value bubble while dragging): only `UsualChart` has it; Strain's heart
  rate, Body's weight, Fitness, Train and Sleep times don't.
- A2 Motion: rings fill and numbers count up on open, values roll when the day changes, light haptics
  on the day control; none with Reduce Motion. The app has almost no animation now.
- A3 The run page: the route coloured by pace (still no map tiles), start and finish dots, and a heart
  rate and pace chart over the run with the climb shaded. It now shows only stats, splits and zones.
- A4 Wording: Strain's headline is a count ("From 805 measured minutes, 40 in workouts"), not a
  sentence; Sleep's Time asleep line wraps to four lines; This week's 241 of 150 has no met mark.

**B. Watch data not read yet** (B1–B3 built; each adds a Health permission; Today's note asks).
- B1 Apple's workout effort, 1–10 (`workoutEffortScore`, `estimatedWorkoutEffortScore`, iOS 18),
  beside our strain on each workout.
- B2 Breathing disturbances (`appleSleepingBreathingDisturbances`, iOS 18): Apple's elevated or not,
  per night, on Sleep; context, not a diagnosis.
- B3 Walking heart rate average on Fitness (lower over months reads fitter), and cadence per run from
  steps in the run.
- B4 Apple's high, low and irregular rhythm alerts on that day's Recovery, read only.
- B5 Mindful minutes and State of Mind (item 14) on the day, later feeding tags.

**C. Larger.**
- C1 A morning note: built in 0.32.0 (D9B).
- C2 Tags (item 12): start collecting now so effects can show once enough real nights exist.
- C3 A month in review: built in 0.33.0 (E1A).
- C4 Easy against hard running time by zone: built in 0.33.0 (E2A).

**Left out:** Apple's Activity rings (Fitness shows them), noise exposure, ECG, a stress score.

## Round after 0.30 (Dec 2026)

Options for each are in [mockups/next.html](../mockups/next.html). Built in 0.31.0: D1A, D2A, D4A, D5A,
D6B and D7A (D2 sits after Stages rather than over them); in 0.32.0: D3A (over the 7 nights the debt
counts, not 14), D9B and D10B. D8 stays a proposal until real runs exist.

- **D1 Tonight's bedtime:** tomorrow's sleep need and your usual wake give a time to be in bed, with
  an optional local reminder. Regularity is what the index already rewards.
- **D2 Heart rate overnight:** the night's heart rate over the stages, its low and when, read when Sleep
  opens. Drinking raised nocturnal resting heart rate about 3 bpm in a smartwatch study
  ([Nutrients 17:1470](https://www.mdpi.com/2072-6643/17/9/1470)); no study found on the low's timing.
- **D3 Owed sleep by night:** each night's sleep minus need over 14 nights, behind "1h 12m owed".
- **D4 A lift session's heart:** strain, average and zones from the stored minutes, on its summary.
- **D5 A workout's zones over time:** a zone-coloured heart-rate line and that workout's own one-minute
  recovery.
- **D6 Cardio fitness for your age:** VO2 max against FRIEND treadmill percentiles by sex and decade
  (7,783 US tests, [10.1016/j.mayocp.2015.07.026](https://doi.org/10.1016/j.mayocp.2015.07.026)); men
  30–39: 25th 35.9, 50th 42.4, 75th 49.2, 90th 56.5; women 30–39: 25.3, 30.2, 36.1, 41.4. Apple's
  estimate can read ~6 low, so say a range.
- **D7 A month of scores:** a calendar of Recovery, Sleep or Strain in the score colours on Trends.
- **D8 Running form:** power, stride length, ground contact time and vertical oscillation on the run
  page against your last 12 runs; no validation of Apple's figures was found.
- **D9 Morning note** (C1): every morning, or only when vitals or sleep are off.
- **D10 Share a workout image:** rendered on the phone, sent only where you pick.

**Recommended:** D1, D2, D4 and D5 first (no new permission, daily use), then D7 and D6; D8 once real
runs exist. Gait speed from the iPhone was checked and left out: its survival evidence is in people
over 65 ([JAMA 2011](https://jamanetwork.com/journals/jama/fullarticle/644554)).

## Round after 0.32 (Dec 2026)

Options are in [mockups/more.html](../mockups/more.html). Built in 0.33.0: E1A, E2A and E5A; E3 and E4
stay proposals.

- **E1 A month in review:** best night, hardest day, Recovery, running, lifting and the weight change
  for a finished month, from stored data; a page from Trends (A) or a card on Today on the 1st (B).
- **E2 Easy and hard running** (C4): zones 1–2 against 3–5 over 4 weeks of runs. Evidence is thin: in
  30 recreational runners a polarized plan improved 10 km time 5.0% against 3.6%, not significant
  ([Muñoz 2014](https://pubmed.ncbi.nlm.nih.gov/23752040/)); show it as a pointer.
- **E3 Tags with their effects** (item 12): night-before tags, then your tagged nights against the rest
  once each has 5. Alcohol's dose-related link to lower HRV and higher night heart rate is the best
  evidenced ([Nutrients 17:1470](https://www.mdpi.com/2072-6643/17/9/1470)). Adds data you enter.
- **E4 Mood from Health** (item 14): State of Mind logs beside the scores, never inferred. Needs a new
  Health read permission.
- **E5 Protein by meal:** each meal against about 0.4 g/kg, the spread a review suggests over 4 meals
  ([Schoenfeld and Aragon 2018](https://pubmed.ncbi.nlm.nih.gov/29497353/)); the day's total matters more.

## End-to-end review after 0.33 (Dec 2026)

Every screen in run 93 walked as a user, the code scanned, and the open questions checked against
studies. Fixed in 0.33.1: rows in four lists (Lifts' Now and Treadmill, USDA results, a meal to fill
in) sat in a button without the row insets, so they drew twice as tall; Today's empty Strain card read
"Nights with your Watch" with no count, now "Needs 14 nights with your Watch". The code has no force
unwraps or TODOs; `try?` is used for sleeps and optional reads only. `LiftSessionView` (756 lines)
and `FoodAddView` (658) break the one-job-per-file rule and are the next to split.

**F. Gaps a user meets** (ranked). Options are in [mockups/review.html](../mockups/review.html); picked
A for each. Built in 0.34.0: F1A, F2A (no VO2 line: VO2 max isn't in the daily inputs), F4A, F5A
(the ring says "left of goal" and the line under it names the bank's number; the bank row kept its
label), F6A. Built in 0.35.0: F3A (caffeine is typed or comes from a barcode; the bundled USDA
foods carry none). F7 and F8 have no mockup.
- **F1 What to do today** (M): Today and Train answer it only indirectly. From Recovery's band and
  the week so far: "a hard session fits", "keep it easy" or "rest counts today", with the next lift
  or run. HRV-guided plans gave a small VO2max gain over fixed plans (ES 0.40,
  [Granero-Gallegos 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7663087/)), small performance
  effects and fewer non-responders ([Flatt and Moya-Ramón 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8507742/));
  word it as a suggestion. Athlytic and WHOOP charge for this.
- **F2 A year in review** (S): E1A's page over a calendar year, from Trends in December and
  January: best month, totals, records, weight and cardio-fitness change.
- **F3 Caffeine and the night** (M): a caffeine value on foods (USDA lists it), the day's last
  caffeine against tonight's bedtime on Today's evening card, written to Health. 400 mg 6 h before bed
  cut objective sleep by over an hour though sleepers didn't notice
  ([Drake 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC3805807/)); dose-timing priors are under item 12.
- **F4 This week's load** (S–M): 7 days of Strain against your usual 4 weeks on Train, as context only.
  The acute:chronic ratio as an injury predictor did no better with random denominators
  ([Impellizzeri 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7534938/)), so no risk zone.
- **F5 Two "left" numbers on Food** (S): the ring counts the daily goal (1,278 left) while the bank
  says 3,109 can be eaten today. Name the ring's basis, or count the bank's allowance when one exists.
- **F6 Strain's caption** (S): on Today it reads as a label ("Run 8.0", "60 min measured"); say what
  the number is ("Run 8.0 of it", "from 60 min of heart rate").
- **F7 Body fat from a smart scale** (S, a new permission): trend only; scales missed DXA fat mass by
  2–4 kg ([JMIR 2021](https://mhealth.jmir.org/2021/4/e22487)).
- **F8 Last meal before bed** (S): observational only (OR 1.43 for night waking within 3 h,
  [PMC7215804](https://pmc.ncbi.nlm.nih.gov/articles/PMC7215804/)); a tag under item 12, not a rule.

Checked, no action: Apple's watchOS 26 Sleep Score uses the same three factors as ours and no
HealthKit read was found for it or for hypertension notifications; total protein against 1.6 g/kg
([Morton 2018](https://pubmed.ncbi.nlm.nih.gov/28698222/)) is already the cut check's.

## Now: no Watch needed

**23. Week plan.** Days for lifts and runs; a missed day moves, without a word. WorkoutKit puts up to 15
planned workouts in the Watch's Workout app with permission
([WWDC23](https://developer.apple.com/videos/play/wwdc2023/10016/)); free signing untested. Plans of
when and where had a small effect on activity, 0.31
([10.1080/17437199.2011.560095](https://doi.org/10.1080/17437199.2011.560095)).

**26. Keep-it-off.** A calm zone around the result, a word at 1.4 kg above, act at 2.3 kg, as in a 314-person
trial (search summary only). A UK trial of weighing support alone found no benefit, so promise nothing.

**Also checked, lower:** protein spread across meals (about 0.4 g/kg a meal; total protein matters most,
[PubMed 29497353](https://pubmed.ncbi.nlm.nih.gov/29497353/)); Visual Intelligence pointing at a food to
find it in My foods ([Apple](https://developer.apple.com/documentation/appintents/visual-intelligence)),
free signing untested; reading earlier food from Health that other apps wrote, worth it only if any exists.

## With the Watch

**Built from this list (0.29):** 8 sleep regularity, 9 exercise minutes, 10 run jumps, 11 vitals and 14's
daylight; their rules and sources are in [scores.md](../scores.md). Left beside them: steps against
mortality (7,000 against 2,000 a day, 47% lower,
[10.1016/S2468-2667(25)00164-1](https://doi.org/10.1016/S2468-2667%2825%2900164-1), observational),
heart-rate drift inside a long run (weak evidence) and Riegel race prediction up to the half marathon
only ([PMC5000509](https://pmc.ncbi.nlm.nih.gov/articles/PMC5000509/)).

**12. Tags.** One tap a day; an effect shows only after enough tagged and untagged nights, with the
count and range. Priors: ~107 mg caffeine wants 8.8 h before bed, 217 mg 13.2 h
([10.1016/j.smrv.2023.101764](https://doi.org/10.1016/j.smrv.2023.101764)), though a trial found
100 mg fine at 4 h ([10.1093/sleep/zsae230](https://doi.org/10.1093/sleep/zsae230)); ~2 drinks cut
REM ([10.1016/j.smrv.2024.102030](https://doi.org/10.1016/j.smrv.2024.102030)); exercise ending
≥4 h before sleep had no effect in 4 million nights
([10.1038/s41467-025-58271-x](https://doi.org/10.1038/s41467-025-58271-x)). Bedtime-to-HRV pairs
stay out.

**14. Mood.** `HKStateOfMind`, logged in the Health app or on the Watch; readable, not yet weighed.

**15. iOS 27.** `heartRateVariabilityRMSSD` and `HKWorkoutZone`. Our RMSSD stays until the two agree
on real nights: Watch beat-to-beat intervals carry 1.15% error
([10.3390/s25082380](https://doi.org/10.3390/s25082380)), its ready SDNN 28.9%
([10.3390/s24196220](https://doi.org/10.3390/s24196220)).

## After a signing probe

[Apple's table](https://developer.apple.com/help/account/reference/supported-capabilities-ios) gives
a free account HealthKit, App Groups and Background Modes; not CloudKit, Push, SiriKit, Time
Sensitive Notifications or Journaling Suggestions.

- **Live Activity rest timer, widgets:** Impactor's source registers an App ID and profile per
  extension (one more of ten a week) and renames App Groups with the team ID. Other sideload
  projects disagree on free-account App Groups; a Live Activity needs none. Untested on the phone;
  `check-app.py` rejects extensions and would change.
- **Auto Refresh:** Impactor (beta) can re-sign from the computer by itself: a tick-box set before
  installing ([FAQ](https://impactor.claration.dev/docs/troubleshooting/faq/)); off now. Its docs
  (Dec 2026) don't say what must keep running or whether it touches other apps' certificate. It
  would end the weekly chore with no app code; try it on one install and check the other apps.
- **AlarmKit rest alert:** rings through silent and Focus, but a countdown expects an extension and
  a forum thread reports late alarms on iOS 26.
- **Paid program, $99 a year:** one-year profiles, plus CloudKit, push and Time Sensitive. The fix
  if weekly re-signing becomes the reason the app goes unused.

## Other apps

| App | Price | Has, FlowState lacks |
|---|---|---|
| [Bevel](https://apps.apple.com/app/id6456176249) | $99.99/yr | Energy Bank, Stress, Biological Age, muscle load, journal, photo food |
| [Athlytic](https://apps.apple.com/app/id1543571755) | $29.99/yr | target exertion, journal effects, 24 widgets |
| [Gentler Streak](https://apps.apple.com/app/id1576857102) | $39.99/yr | sick or break status, recaps, Live Activity |
| [Hevy](https://apps.apple.com/app/id1458862350) | $23.99/yr | supersets, drop sets, Live Activity |
| [MacroFactor](https://macrofactor.com/) | not checked | label scan, Live Activity |
| [WHOOP](https://www.whoop.com/us/en/thelocker/2026-whats-new/) | not checked | text journal, per-exercise volume, Healthspan |

Items 4, 5, 12 and 16 match what these apps charge for.

## What Apple adds

iOS 27.3, due December 2026, redesigns Health on Apple Intelligence iPhones with Insights, a Health Age and
new Vitals ([MacRumors](https://www.macrumors.com/2026/11/03/ios-27-3-health-app/)), and Fitness gains
Gym Strength ([9to5Mac](https://9to5mac.com/2026/11/23/ios-27-3-adds-new-features-in-six-iphone-apps-details-here/)).
No food diary is reported. Items 7, 11 and 15 wait to see what it covers.

## Not recommended

- **Planning tomorrow's food, shopping list:** mocked up, and Akshat doesn't want it.
- **Apple's on-device model for meals or summaries:** offline and free, but it breaks the no-LLM rule, needs
  an Apple Intelligence iPhone, and the typed-meal rules already read sentences.
- **Water count, movement reminders, SideStore:** the Watch already reminds to stand; SideStore adds
  a second signing setup.
- **Watch energy as maintenance:** 28% mean error over 56 studies
  ([Ole Miss](https://olemiss.edu/news/2025/06/apple-watch-accuracy-study/index.html)); what to do
  instead is in [calories.md](calories.md).
- **Biological age, energy bank, stress score:** no formula validated from these inputs was found;
  they break Honest numbers.
- **Acute:chronic workload ratio:** no supporting evidence
  ([10.1123/ijspp.2019-0864](https://doi.org/10.1123/ijspp.2019-0864)).
- **Automatic deloads:** a full week off gave no growth gain and less strength
  ([10.7717/peerj.16777](https://doi.org/10.7717/peerj.16777)).
- **Scheduling training by HRV:** small and not significant for VO2max (0.20)
  ([10.3390/ijerph181910299](https://doi.org/10.3390/ijerph181910299)).
- **Running power, vertical oscillation:** no common standard; devices disagree.
- **Scored sleep stages:** see 8.
- **Cloud photo calories, LLM coach:** network and privacy; ruled out in [CLAUDE.md](../CLAUDE.md).
- **Own Watch app, phone GPS, Pushups:** already out in
  [features.md](../features.md#not-at-launch).
