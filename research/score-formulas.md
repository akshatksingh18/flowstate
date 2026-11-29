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
- **Source check before coding.** A rule taken from WHOOP is checked against published
  research or Apple's documentation first, and replaced or flagged if it doesn't hold. The
  maintenance section and the [source check](#source-check) record the results.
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

1. Each input gets a robust z-score against its own prior nights (**Decision 9**) and is
   oriented so that + means good for recovery.
2. The composite is z = Σ wᵢ·zᵢ / Σ wᵢ, summed over the inputs present. Missing inputs drop
   out and the other weights renormalise; nothing is filled in.
3. Score = 100 / (1 + e^(−z)). A night like your usual scores 50, ±1 z scores 73 or 27, and
   ±2 z scores 88 or 12.
4. Bands: **Decision 8**.
5. **Gates.**
   - HRV is required, from at least 2 heartbeat series inside the main sleep.
   - Each input is used only once it has 14 baseline nights (**Decision 5**).
   - At least 2 inputs and a weight of 0.5 are needed.
6. **Screen.** It shows each input's contribution, ranked: "HRV 12% below your usual, −9".
7. **Changes from WHOOP.**
   - HRV is required: without it, one input would carry the score.
   - The resting heart rate comes from the Watch's samples during sleep (WHOOP used its 1 Hz
     lowest 30 min).
   - Weights and mapping are kept; bands and baseline follow the source check.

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

- **Need for night N.** Base need + ¼ × sleep debt − naps on day N, clamped to 6–11 h at
  ages 18–25 and 6–10 h from 26 (source check).
  - Base need comes from **Decision 4**.
  - Sleep debt is Σ max(0, base need − asleep) over the last 7 nights.
  - WHOOP's repayment rule is kept: a quarter of the debt per night.
- **Stages** (core, deep, REM) are shown but not scored. Apple's score doesn't use them either,
  and wrist staging is an estimate.
- **Gates.** It needs a main sleep with Watch samples. Consistency needs 5 prior nights; until
  then the score is the points earned out of 70, labelled "consistency: 3 of 5 nights".
- **Changes from WHOOP.** WHOOP's sleep performance was asleep ÷ need alone. Consistency and
  interruptions are added, and the need is an explicit target instead of WHOOP's noisy estimate.

Source for the 7 h adult floor and an 8 h default target: Watson et al.
2015 ([doi](https://doi.org/10.5665/sleep.4716)).

## Maintenance calories (kcal/day)

A formula estimate only, recomputed each day from that day's measured data and labelled an
estimate. There is no adjustment period and no calibration from weight change. Every part is
shown with its numbers. The calorie goal is typed once and never moves; maintenance is shown
beside it.

maintenance = BMR + walking + running + digestion

- **BMR:** Mifflin–St Jeor, 10·kg + 6.25·cm − 5·age, +5 for men, −161 for women. kg is the
  seven-day mean weigh-in (`BodyProgress.sevenDayMean`); height, age and sex come from
  **Decision 3**. Without them there is no estimate, and the screen says what is missing.
  - It is the equation most likely to land within 10% of measured resting energy in adults
    ([Frankenfield 2005](https://pubmed.ncbi.nlm.nih.gov/15883556/)); about 1 in 5 people fall
    outside 10% ([Frankenfield 2003](https://pubmed.ncbi.nlm.nih.gov/12963943/)), and it is less
    reliable for athletes ([2023 meta-analysis](https://pubmed.ncbi.nlm.nih.gov/37632665/)).
- **Walking:** 0.5 kcal per kg per km of the Watch's walking distance outside runs: ACSM's net
  walking cost, 0.1 mL O₂/kg/m at about 5 kcal per litre. Measured distance already reflects
  stride length, which is all a steps-per-mile figure corrects for.
  - ACSM validates it for 50–100 m/min. One study found it close to measured
    ([Hall 2004](https://pubmed.ncbi.nlm.nih.gov/15570150/)); a cadence-equation study found it
    about 1 MET low on a treadmill ([2020](https://pubmed.ncbi.nlm.nih.gov/32555022/)). So it
    leans low.
- **Running:** 0.005·kg·(c·m run + 0.1·m walked inside the run + 0.9·m climbed), from Watch
  running workouts (ACSM's running and walking terms, 0.005 = 5 kcal/L ÷ 1000).
  `WorkoutRecord` gains distance and elevation gain for this.
  - c is **Decision 7**. Net running cost is about 1 kcal/kg/km whatever the speed (c = 0.2),
    as Margaria et al. 1963 measured ([doi](https://doi.org/10.1152/jappl.1963.18.2.367)).
- **Digestion:** 20% of protein kcal, 5% of carbohydrate, 0% of fat, the low end of each range
  in [Westerterp 2004](https://doi.org/10.1186/1743-7075-1-5) (20–30%, 5–10%, 0–3%). An entry
  without macros adds 5% of its kcal, the low end of that review's mixed-diet range. 0 until food
  is logged.
- **Not counted:**
  - Lifting and other workouts; their own estimate is shown beside maintenance.
  - Everyday non-walking activity (chores, standing, fidgeting). Ohkawara et al. found it moves
    total energy as much as steps do, and no formula here measures it. On active days the
    estimate therefore runs low, which is why Apple's number is shown beside it
    (**Decision 6**).

On a synthetic day (80 kg, 178 cm, 30, man, 10,000 steps over 7.5 km, no run, 150 g protein,
250 g carbohydrate, 80 g fat logged):

| Method | kcal |
|---|---|
| BMR alone | 1,768 |
| This formula: 1,768 + 300 walking + 170 digestion | 2,238 |
| Influencer table: 10,000 steps ≈ 4 miles → BMR × 1.3 (× 1.4 with his +0.1) | 2,298 (2,475) |
| Old "lightly active" × 1.375 | 2,430 |
| Ohkawara 2011, calorimeter, ~9,000 steps, PAL 1.42 | 2,510 |
| Ohkawara 2011, free-living, ~10,000 steps, PAL 1.73 | 3,058 |

The influencer analysis Akshat shared, checked:

- Right: the 1.2–1.9 activity labels are vague, and tying activity to a measured count is
  better. This formula does that with measured distance.
- A flat 100 kcal per mile ignores body weight. Net walking is about 0.5 kcal/kg/km, which is
  100 kcal per mile only near 124 kg; at 80 kg it is about 64.
- Its multipliers sit below the paper it cites. Ohkawara et al. measured PAL 1.42 at about 9,000
  steps in a calorimeter, where the table gives about 1.3.
- In free-living adults that paper found no significant link between steps and PAL, so steps
  can't carry the whole activity term. The "+0.1 for other stuff" is a guess at that gap.

Source: Ohkawara et al. 2011 ([PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC3245484)).

## Source check

Every rule taken from WHOOP, checked against published sources. "FlowState's own" means no
published source exists; the rule stays only with its reason, and the screen labels it.

**Recovery**

- **Input weights:** FlowState's own. A review of 14 composite wearable scores found none
  transparent or validated, and warned that sleep and HRV double count, since a short night
  lowers HRV ([2025 review](https://doi.org/10.1515/teb-2025-0001)). The weights are shown on
  screen; the +1 z cap on a long night is kept for that reason.
- **Baseline length:** HRV practice uses 40–60 days and a personal normal range, not 30 nights
  ([AIS guide](https://www.ais.gov.au/__data/assets/pdf_file/0013/1130260/HRV-BPG_FINAL.pdf);
  [Vesterinen 2016](https://pubmed.ncbi.nlm.nih.gov/26909534/)) (**Decision 9**). A 7-day mean
  of ln RMSSD tracks adaptation better than one night, so the screen shows it beside the score.
- **0–100 map:** the logistic curve is display only, with no source; any curve that keeps the
  order would do. It stays because 50 means "a usual night".
- **Bands:** WHOOP's 67/34 have no source. Research reads a change as meaningful only when it is
  larger than the smallest worthwhile change, about 3% for HRV and 2% for resting HR
  ([Buchheit 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC3936188)), so yellow should be the
  personal normal range (**Decision 8**).
- **Respiratory rate and temperature:** studied as illness signals, where a rise is what matters
  ([challenge-cohort study](https://pmc.ncbi.nlm.nih.gov/articles/PMC8482058)); one small cohort
  saw no skin-temperature change ([CEDiD](https://pmc.ncbi.nlm.nih.gov/articles/PMC11973797/)).
  This supports Decision 2's rise-only rule and their low weights.

**Strain**

- **Banister weighting:** the coefficients are widely reproduced, but the weighting is called
  somewhat arbitrary and Banister TRIMP retested poorly (15.6% CV) in one validity study
  ([review](https://export.arxiv.org/pdf/2503.14841)). It was built for exercise sessions, so on
  screen Strain is an index, not a measured cost.
- **Quiet-waking subtraction:** supported in principle. The flex heart-rate method, standard for
  free-living energy since the late 1980s, treats heart rate below a personal flex point as
  resting, because heart rate barely tracks energy at light activity
  ([Ceesay 1989](https://www.cambridge.org/core/product/identifier/S0007114589000267/type/journal_article)). The 0.40 cap is FlowState's own.
- **Scale:** WHOOP says only that Strain is logarithmic, inspired by Borg's exertion scale, and
  that 21 would take 24 hours at max heart rate
  ([WHOOP](https://www.whoop.com/thelocker/how-does-whoop-strain-work-101)). The 400 cap and
  curvature 15 are FlowState's own display calibration; the screen calls it FlowState's Strain
  and claims no match with WHOOP's.
- **Watch sampling:** Apple says the newest Watches measure as often as every 5 s all day
  ([Apple](https://support.apple.com/en-us/120277)); older models' daytime rate is not
  published, so the 10 min cover is checked on Akshat's Watch in the phase 1 probe.

**Sleep**

- **Repaying a quarter of the debt per night:** consistent with research, not derived from it.
  One hour of sleep debt took about four days of extended sleep to repay
  ([Kitamura 2016](https://doi.org/10.1038/srep35812)); one 10-hour night after five 4-hour
  nights did not fully recover ([Banks 2010](https://pubmed.ncbi.nlm.nih.gov/20815182/)); some
  measures were still impaired after three recovery nights
  ([Belenky 2003](https://pubmed.ncbi.nlm.nih.gov/12603781/)). The 7-night window is FlowState's
  own.
- **Clamp on need:** replaced. The National Sleep Foundation recommends 7–9 h for adults and
  calls 6 h up to 11 h (ages 18–25) or 10 h (26–64) "may be appropriate"
  ([Hirshkowitz 2015](https://pubmed.ncbi.nlm.nih.gov/29073412/)), so the clamp follows age. The
  upper bounds were read from fragments of the paper's table; confirm them when coding.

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
6. **Maintenance estimate.**
   - **The formula above, with Apple's active plus basal energy beside it** (recommended): every
     part is shown, and Apple's number covers the non-walking activity the formula misses.
   - Or the influencer's step table (BMR × 1.2–1.6): simple, but blind to body weight and below
     the paper it cites.
   - Or Apple's active plus basal energy alone: it can't be split into parts.
7. **Running cost.**
   - **c = 0.2, about 1 kcal/kg/km** (recommended): the measured average.
   - Or WHOOP's c = 0.17 (0.85 kcal/kg/km): Akshat's deliberately conservative budget, about 15%
     below the measured average.
8. **Recovery bands.**
   - **Yellow is your normal range, within ±0.5 z of usual** (recommended): green 62 and up, red
     38 and below. A change inside it is smaller than research treats as meaningful.
   - Or WHOOP's 67/34 (about ±0.7 z).
9. **Recovery baseline.**
   - **Up to 60 prior nights** (recommended): the HRV norm; still usable from 14.
   - Or 30 nights: follows recent change faster, but noisier.
