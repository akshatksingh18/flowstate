# Score and maintenance formulas (draft for review)

Proposed Recovery, Strain and Sleep formulas and the maintenance-calorie estimate; nothing here
is implemented. Once Akshat approves them, the accepted rules move to
[architecture.md](../architecture.md), the code goes into `Scores/` and this file is removed.
The starting point is WHOOP's code (`packages/analytics/`, `lib/compute/`), adjusted for Watch
data. Its decisions are marked **Decision**.

## Shared rules

- Every score is computed only from stored `DailyInputs` (plus Strain's heart-rate minutes,
  below), carries a `version`, and keeps each input's value, baseline and contribution for the
  screen.
- A baseline uses **prior days only**, never today. Its centre is the median and its spread is
  MAD × 1.4826, which robust z-scores need; when MAD is 0 it falls back to mean and SD.
- No population default is ever shown as a personal number. A score without enough data says
  what it is waiting for ("Recovery: 9 of 14 nights").

## Recovery (0–100)

For day D, from the main sleep that ended on D.

| Input | Value | Weight | Counts as better when |
|---|---|---|---|
| HRV | ln(overnight RMSSD) | 0.35 | higher |
| Resting heart rate | sleeping HR (**Decision 1**) | 0.25 | lower |
| Sleep | minutes asleep | 0.20 | higher; a long night adds at most +1 z |
| Respiratory rate | overnight mean | 0.12 | lower (**Decision 2**) |
| Wrist temperature | Apple's nightly value | 0.08 | lower (**Decision 2**) |

1. Each input gets a robust z-score against its own last 30 nights and is oriented so that +
   means good for recovery.
2. The composite is z = Σ wᵢ·zᵢ / Σ wᵢ, summed over the inputs present. Missing inputs drop
   out and the other weights renormalise; nothing is filled in.
3. Score = 100 / (1 + e^(−z)). A night like your usual scores 50, ±1 z scores 73 or 27, and
   ±2 z scores 88 or 12.
4. Bands: green 67 and up, yellow 34–66, red 33 and below (WHOOP's bands).
5. **Gates.**
   - HRV is required, from at least 2 heartbeat series inside the main sleep.
   - Each input is used only once it has 14 baseline nights (**Decision 5**).
   - At least 2 inputs and a weight of 0.5 are needed.
6. **Screen.** It shows each input's contribution, ranked: "HRV 12% below your usual, −9".
7. **Changes from WHOOP.**
   - HRV is required: without it, one input would carry the score.
   - The resting heart rate comes from the Watch's samples during sleep (WHOOP used its 1 Hz
     lowest 30 min).
   - Weights, mapping and bands are kept.

Sources: whole-night ln RMSSD against a rolling personal baseline follows Plews et al. 2013
([doi](https://doi.org/10.1007/s40279-013-0071-8)); WHOOP's input set is described in its
[Recovery article](https://support.whoop.com/s/article/WHOOP-Recovery).

## Strain (0–21)

Heart-rate load above an ordinary waking day, on WHOOP's 0–21 log scale.

1. **Heart-rate minutes.** The day's Watch HR samples outside the main sleep and naps are turned
   into per-minute means. Each sample covers the time to the next one, at most 10 min, so the
   sparse daytime readings (every few minutes at rest) count for the time they plausibly cover,
   while workout readings (every few seconds) count in full. `DailyInputs` v2 stores these
   minutes so Strain recomputes when an anchor changes.
2. **Intensity.** x = (HR − RHR) / (HRmax − RHR), clamped to 0–1.
   - RHR is the median of the Recovery resting-HR baseline.
   - HRmax is the higher of Tanaka's 208 − 0.7·age and the highest workout HR of the last 180
     days.
   - Age and sex come from **Decision 3**.
3. **Banister load per minute.** f(x) = x · k·e^(b·x), with k = 0.64 and b = 1.92 for men, or
   0.86 and 1.67 for women.
4. **Net load.** Ordinary waking costs load too: 16 waking hours near 25% of heart-rate reserve
   come to about 250 units before any exercise. So each minute counts max(0, f(x) − f(q)).
   - q is your quiet-waking level: the median of each day's median waking x, over the last 30
     days, capped at 0.40.
5. **Scale.** u = min(1, net / 400); strain = 21 · ln(1 + 14u) / ln 15.
   - On WHOOP's anchor profile this puts a 60 min walk near 3, a 45 min moderate run near 9 and
     a 90 min hard session near 17.
   - Tests regenerate those anchors with this per-minute rule.
6. **Workout strain.** The same map, applied to one workout's minutes. A day's strain is not the
   sum of its workouts' strains: net loads add, strains don't.
7. **Gates.** Strain needs the RHR and HRmax anchors, 7 days of quiet-waking history and at
   least 60 measured waking minutes. The screen shows its coverage: "from 212 measured minutes,
   48 in workouts".
8. **Changes from WHOOP.** WHOOP integrated a 1 Hz stream. Here, daytime load outside workouts is
   coarser, and the screen says so.

Sources: TRIMP as Morton, Fitz-Clarke and Banister 1990
([doi](https://doi.org/10.1152/jappl.1990.69.3.1171)); HRmax as Tanaka et al. 2001
([doi](https://doi.org/10.1016/S0735-1097(00)01054-8)). The 400 cap and the curvature of 15
are WHOOP's own display calibration, not published constants.

## Sleep (0–100)

Three parts, with the same 50/30/20 split as Apple's Sleep Score
([Apple](https://support.apple.com/guide/watch/apded441a669)), so the two can be compared. The
rules inside each part are FlowState's own and are shown.

| Part | Points | Full points | Zero points |
|---|---|---|---|
| Duration | 50 | asleep ≥ tonight's need | linear down to 0 asleep |
| Bedtime consistency | 30 | sleep onset within 15 min of the median of the prior 13 nights | 150 min or more away |
| Interruptions | 20 | 10 min awake or less after falling asleep | 70 min or more awake |

- **Need for night N.** Base need + ¼ × sleep debt − naps on day N, clamped to 6–11 h.
  - Base need comes from **Decision 4**.
  - Sleep debt is Σ max(0, base need − asleep) over the last 7 nights.
  - WHOOP's repayment rule is kept: a quarter of the debt per night.
- **Stages** (core, deep, REM) are shown but not scored. Apple's score doesn't use them either,
  and wrist staging is an estimate.
- **Gates.** It needs a main sleep with Watch samples. Consistency needs 5 prior nights; until
  then the score is the points earned out of 70, labelled "consistency: 3 of 5 nights".
- **Changes from WHOOP.** WHOOP's sleep performance was asleep ÷ need alone. Consistency and
  interruptions are added, and the need is an explicit target instead of WHOOP's noisy estimate.

Source for the 7 h adult floor behind the 6 h clamp and an 8 h default target: Watson et al.
2015 ([doi](https://doi.org/10.5665/sleep.4716)).

## Maintenance calories (kcal/day)

Two labelled numbers: a **starting estimate** from day one, and **measured maintenance** from
your own food log and weight once there are 14 days of them. The influencer analysis Akshat
shared (a step-based multiplier, then a two-week adjustment) has the right shape; FlowState uses
the same shape with measured inputs instead of a lookup table.

### Starting estimate (Decision 6)

estimate = BMR + walking + running + digestion

- **BMR:** Mifflin–St Jeor, 10·kg + 6.25·cm − 5·age, +5 for men, −161 for women. kg is the
  seven-day mean weigh-in (`BodyProgress.sevenDayMean`); height, age and sex come from
  **Decision 3**. Without them there is no estimate, and the screen says what is missing.
- **Walking:** 0.5 kcal per kg per km of the Watch's walking distance outside runs (ACSM's net
  walking cost, 0.1 mL O₂/kg/m at about 5 kcal per litre). Measured distance already reflects
  stride length, which is all a steps-per-mile figure corrects for.
- **Running:** WHOOP's Method 1, 0.005·kg·(0.17·m run + 0.1·m walked inside the run + 0.9·m
  climbed), from Watch running workouts. `WorkoutRecord` gains distance and climb for this.
- **Digestion:** WHOOP's rule: 20% of protein kcal, 5% of carbohydrate, 0% of fat, capped at 20%
  of the entry. 0 until food is logged.
- **Lifting and other workouts** are not added; their estimate is shown beside it, as in WHOOP.

On a synthetic day (80 kg, 178 cm, 30, man, 10,000 steps over 7.5 km, no run, 150 g protein,
250 g carbohydrate, 80 g fat logged):

| Method | kcal |
|---|---|
| BMR alone | 1,768 |
| This estimate: 1,768 + 300 walking + 170 digestion | 2,238 |
| Influencer table: 10,000 steps ≈ 4 miles → BMR × 1.3 (× 1.4 with his +0.1) | 2,298 (2,475) |
| Old "lightly active" × 1.375 | 2,430 |
| Ohkawara 2011, calorimeter, ~9,000 steps, PAL 1.42 | 2,510 |
| Ohkawara 2011, free-living, ~10,000 steps, PAL 1.73 | 3,058 |

What the influencer analysis gets right, and its limits:

- Right: the 1.2–1.9 activity labels are vague, tying activity to a measured count is better,
  and any estimate should be checked against weight after about two weeks.
- A flat 100 kcal per mile ignores body weight. Net walking is about 0.5 kcal/kg/km, which is
  100 kcal per mile only near 124 kg; at 80 kg it is about 64.
- Its multipliers sit below the paper it cites. Ohkawara et al. measured PAL 1.42 at about 9,000
  steps in a calorimeter, where the table gives about 1.3.
- In free-living adults that paper found no significant link between steps and PAL: non-walking
  activity mattered as much. Steps can't carry the whole activity term; only the log-and-weight
  check below sees the rest. The "+0.1 for other stuff" is a guess at that gap.

So the table is a conservative budgeting estimate, not a more accurate one, which is also what
WHOOP's Budget is. Source: Ohkawara et al. 2011
([PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC3245484)).

### Measured maintenance (Decision 7)

From day 14, over the last 28 days (at least 14):

maintenance = mean intake on complete days − weight trend × E

- **Intake:** kcal on days marked complete in the food diary; a day without the mark is left
  out, since partial logs would make maintenance look low. At least 10 complete days.
- **Weight trend:** the Theil–Sen slope of daily weights in kg per day, from at least 8 weigh-in
  days spanning 14 or more. A median of pairwise slopes, so one salty dinner doesn't swing it.
- **E, energy per kg:** 7,700 kcal/kg fits fat tissue, but lean people lose lower-density weight
  (Hall 2008, [doi](https://doi.org/10.1038/sj.ijo.0803720)) and early change is partly water.
  Until the window spans 42 days the screen shows the range over 4,858–7,700 kcal/kg (WHOOP's
  envelope) and the slope's interval: "2,610 (2,480–2,740) from 24 logged days, 19 weigh-ins".
- It replaces the estimate as the headline; the estimate stays beside it. The calorie goal
  moves only as **Decision 8** says.
- **Changes from WHOOP.** Walking uses measured distance instead of a per-step constant; the
  food-and-weight calibration becomes the headline after 14 days instead of a side display.

## Decisions for Akshat

1. **Recovery's resting heart rate.**
   - **Mean HR during the main sleep** (recommended): ready the moment you wake.
   - Or Apple's daily resting HR: Apple's own number, but it can still change later in the day.
2. **Respiratory rate and wrist temperature.**
   - **Only a rise counts against Recovery, and a drop is neutral** (recommended): a cold wrist
     is not a recovered body.
   - Or WHOOP's rule, where lower always counts as better.
3. **Age, sex and height** (Strain and BMR).
   - **Read date of birth, biological sex and height from Apple Health** (recommended): three
     more read permissions, no typing.
   - Or entered once in Settings.
4. **Sleep need.**
   - **A target you set, 8 h by default** (recommended): labelled as your target.
   - Or estimated from your longer nights, as WHOOP did. That estimate is noisy and sat near the
     clamp most of the time.
5. **Calibration.**
   - **Recovery appears after 14 nights** (recommended).
   - Or after 7 nights, sooner but noisier.
6. **Starting maintenance estimate.**
   - **BMR + walking distance + runs + digestion** (recommended), with Apple's active plus basal
     energy shown beside it as Apple's number: conservative, and every part is shown.
   - Or the influencer's step table (BMR × 1.2–1.6): simple, but blind to body weight and below
     the paper it cites.
   - Or Apple's active plus basal energy alone: it can't be split into parts.
7. **Measured maintenance.**
   - **Shown after 14 days of complete logs and weigh-ins, as the headline** (recommended).
   - Or the estimate only.
8. **The calorie goal.**
   - **Stays as you typed it, with maintenance beside it** (recommended), as in WHOOP.
   - Or every 14 days the app suggests a new goal from measured maintenance, which you accept or
     ignore.
