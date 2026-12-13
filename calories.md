# Calorie burn research

The evidence and worked numbers behind Energy v2, FlowState's calories burned. Akshat accepted the proposal
below (option A on every mockup line); [scores.md](scores.md) owns the formulas as built. Worked numbers use a
synthetic 80 kg, 178 cm, 30-year-old man; sources checked Dec 2026.

## What decides accuracy

Error each part can add to one day, largest first:

| Part | Typical error | Why |
|---|---|---|
| Being awake (sitting, standing, chores) | v1 leaves out ~400 kcal | v1 counts nothing between sleep and walking |
| Resting rate (BMR) | ±10% (±180 kcal) for 4 in 5 people | Mifflin is the best formula, but still a formula |
| Lifting | ±40%, 180–370 kcal an hour | no field method is validated; muscle mass and anaerobic work dominate |
| Logged treadmill | ±5–15% | speed and grade equations are well validated |
| Digestion | v1 ~70 kcal low | v1 uses the bottom of each range |
| Steps | ±20–30 kcal | small, and the walking rules agree |

No wrist device or formula gets one day within a few percent. The calories learned from food and weight
(scores.md) are the only measure of the real total: weight alone pins intake within ~130 kcal/day over weeks
([Hall 2015](https://doi.org/10.3945/ajcn.115.111070)). So the plan is **a minute-by-minute model for the
day's shape, matched to learned calories for its level**.

## What the Watch gives

- **Apple's active and basal energy** (read): Apple fuses heart rate, wrist motion, GPS and your height, weight,
  age and sex ([Apple](https://support.apple.com/105002)). Validation errors run from 9.7% (running) to 152%
  (walking) across 8 studies; too varied to pool ([living review](https://doi.org/10.1038/s41746-025-02238-1)).
  A 56-study meta-analysis puts the mean error at 28%
  ([Ole Miss](https://olemiss.edu/news/2025/06/apple-watch-accuracy-study/index.html)). Keep it beside ours,
  never added.
- **By workout type:** running is the best case, 12.7–27.7% off on treadmill and track (Series 6,
  [J Sci Med Sport 2023](https://www.sciencedirect.com/science/article/pii/S1440244023001779)); five
  activities in one study varied 14.7–24.9%, rated poor ([pubmed 34957939](https://pubmed.ncbi.nlm.nih.gov/34957939/));
  walking came to about 13% when the right workout type was chosen
  ([Frontiers 2026](https://www.frontiersin.org/journals/digital-health/articles/10.3389/fdgth.2026.1926837/full)).
  No cycling- or strength-specific validation was found; lifting is the lifting section's range.
- **Getting the best from it** ([Apple](https://support.apple.com/105002), [calibrate](https://support.apple.com/105048)):
  height, weight, age and sex current in the Watch app (Health Details); 20 minutes of outdoor walking
  or running at each usual pace to calibrate; the closest workout type (Indoor Walk or Indoor Run on a
  treadmill, Traditional Strength Training for lifts, Other when none fits); the Watch snug on the wrist.
- **Heart rate** (read): close to a chest strap overall (bias −0.3 bpm, limits ±7) and under 10% error in
  exercise in 10 of 11 studies, worse as effort rises (same review).
- **Indoor walks**: on a treadmill the Watch works from arm motion and heart rate; it can't see the belt's grade,
  and holding the rails stops the arm swing. Calibrating outdoors teaches it your stride; Apple says
  nothing about incline ([Apple](https://support.apple.com/105048)).
- **`physicalEffort`** (not read yet): Apple's own minute-by-minute METs from motion, excluding heart rate,
  recorded automatically, iOS 17 and watchOS 10
  ([Apple](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/physicaleffort)).
  Accuracy unpublished. It could measure the "being awake" level directly; worth testing on real days.
- Also useful: steps and distance, flights climbed (not read), VO2 max (reads ~6 mL/kg/min low, same review),
  sleep times, and workouts with type, length and heart rate.

## The day, minute by minute

Every minute gets one rate; the day is their sum plus digestion. Each source covers its own minutes only, so
nothing counts twice (a logged treadmill session replaces the Watch's steps and workout for those minutes).

| Minutes | Rate |
|---|---|
| Asleep (Watch) | BMR |
| A logged session | its equation below |
| Walking outside sessions | 0.5 kcal/kg/km above rest, as now |
| Runs and other Apple workouts | runs as now; others Apple's energy, labelled |
| Everything else awake | BMR × the awake factor (1.3 to start) |

## Resting rate

Mifflin–St Jeor stays: within 10% of measured for about 4 in 5 adults, fewer in older people
([2013](https://pubmed.ncbi.nlm.nih.gov/23631843/), [2003](https://pubmed.ncbi.nlm.nih.gov/12963943/)). Body
composition explains most of the rest ([Byrne 2005](https://doi.org/10.1152/japplphysiol.00023.2004)); the
match to learned calories absorbs it. Here BMR is 1,768 kcal, 0.92 kcal/kg/h.

## Being awake: the missing term

Sitting quietly is 1.0 MET, standing 1.3, fidgeting 1.5–1.8
([2024 Compendium](https://pacompendium.com/inactivity/)). One standard MET (1 kcal/kg/h) overstates most
people's rest, on average by 20% ([Byrne 2005](https://doi.org/10.1152/japplphysiol.00023.2004)), so
FlowState should count activities as **multiples of your own BMR** (the Compendium's corrected METs:
[pacompendium.com](https://pacompendium.com/corrected-mets/)).

A desk day (8 h asleep, 3 km walked, 2,395 kcal eaten):

| Awake factor | Total | PAL |
|---|---|---|
| v1 (nothing for being awake) | 2,082 | 1.18 |
| 1.0 × BMR | 2,153 | 1.22 |
| 1.3 × BMR | 2,488 | 1.41 |
| 1.5 × BMR | 2,711 | 1.53 |

Measured free-living people rarely sit below a PAL of 1.4: sedentary lifestyles run 1.40–1.69
([FAO/WHO/UNU](https://www.fao.org/4/Y4249E/y4249e0j.htm)). So v1 reads about 400 kcal low on a quiet day.
1.3 is the start; the match to learned calories finds your own.

## Steps around the house

4,000 steps at home (cadence 80, 0.55 m stride) come to 88 kcal by the distance rule and 97 by a cadence
equation (VO2 = 1.811 + 0.02014·c + 0.000743·c² mL/kg/min, 23–35% closer than ACSM's speed equation:
[Moore 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC7896743/)). Short starts and stops cost 20–60% more
than steady walking over the same distance, in 10 people
([Luciano 2024](https://doi.org/10.1098/rspb.2024.1220)): too small a study to add, and the match to learned
calories covers it. **Keep the distance rule.**

## A treadmill session you log

Start and stop in FlowState with speed and incline (a new segment when either changes). The Load Carriage
Decision Aid equation (gross, W/kg; S in m/s, G in %) was the most accurate published model uphill in an
independent test ([Cruz & Yang 2022](https://doi.org/10.1371/journal.pone.0267120), from
[Looney 2019](https://doi.org/10.1249/MSS.0000000000002002)):

`W/kg = 1.44 + 1.94·S^0.43 + 0.24·S^4 + 0.34·S·G·(1 − 1.05^(1 − 1.1^(G + 32)))`

30 minutes, above BMR:

| Speed | Grade | LCDA | ACSM | v1 from distance |
|---|---|---|---|---|
| 3.0 mph | 0% | 115 | 102 | 97 |
| 3.0 mph | 5% | 178 | 189 | 97 |
| 3.0 mph | 10% | 261 | 276 | 97 |
| 3.5 mph | 5% | 216 | 219 | 113 |

So 5% almost doubles a flat walk, and v1 misses all of it. LCDA's error is ±0.42 W/kg (about ±15 kcal per 30
minutes here); in the independent test it read 13% low uphill. Holding the front panel cut oxygen use 16% at
4% grade and 26% at 12% (20 people, a conference abstract:
[Hoover](https://digitalcommons.wku.edu/ijesab/vol9/iss2/31)), so the number assumes hands off, and a
"Held the rails" switch takes that share off. Treadmill
running uses ACSM's running equation (VO2 = 3.5 + 0.2·v + 0.9·v·grade, v in m/min), the same climb term as
runs today.

## Lifting

- **No method is validated in the field.** Across 166 studies, a multi-exercise session ran 6–62 kJ/min (1.4–15
  kcal/min) and wearables erred by 15–57% in both directions
  ([2024 review](https://doi.org/10.1007/s40279-024-02047-8)). The Watch was not valid for energy in resistance
  exercise ([Boudreaux 2018](https://read.qxmd.com/read/29189666)).
- **Muscle mass dominates.** A set to failure at 80% of 1RM cost 36 kcal/min in the half squat and 9 in the
  biceps curl; leg-press sessions burned ~90 kcal against ~52 for chest flyes
  ([review](https://doi.org/10.1007/s40279-024-02047-8),
  [Farinatti 2011](https://pubmed.ncbi.nlm.nih.gov/21993043/)).
- **Heart rate misleads here.** Anaerobic work can be over 40% of the cost and doesn't show in heart rate or
  oxygen. Heart rate tracked energy within 10% in light sets (12–24% of 1RM, the only loads tested), and the
  energy per beat differed twofold between exercises
  ([2019](https://pmc.ncbi.nlm.nih.gov/articles/PMC6705857/)). A cardio-based heart-rate equation
  ([Keytel 2005](https://pubmed.ncbi.nlm.nih.gov/15966347/)) gives 430–700 kcal an hour at an average
  heart rate of 100–130, against the Compendium's 260–440 for this person.
- **Rest between sets** costs real energy (phosphate refilling), and oxygen use stays high for at least 30
  minutes afterwards (review). The Compendium's session METs already include typical rests.

**Proposed:** corrected METs over the session's minutes, from the lift log. Base 3.5 (multiple exercises, 8–15
reps), rising to 5.0 as the share of large-muscle sets (quads, glutes, hamstrings, back) rises; 5.8 when most
sets are supersets or drop sets with rests under a minute
([Compendium](https://pacompendium.com/conditioning-exercise/)). Rest beyond 5 minutes counts as awake time,
and afterburn adds 10% of the net cost. The blend and both numbers are FlowState's own; shown as a range
(here 184–368 net for an hour), with Apple's number beside it. Heart rate stays out of the calories.

## Food digestion

Ranges: protein 20–30%, carbs 5–10%, fat 0–3%, alcohol 10–30%; a mixed diet about 10%
([Westerterp 2004](https://doi.org/10.1186/1743-7075-1-5)). For 2,395 kcal with 180 g protein, v1's bottom
values give 194 kcal (8.1%), the midpoints 265 (11.1%). At equal calories, 80 g protein instead of 180 g costs
~70 kcal less. **Use the midpoints (25%, 7.5%, 1.5%) and 10% when macros are unknown** (v1: 5%).

Left out: whole against processed food (~10% of the digestion cost, one study of 17,
[2010](https://pubmed.ncbi.nlm.nih.gov/20613890/)), and labels overstating whole nuts (almonds by 32%:
[Novotny 2012](https://pubmed.ncbi.nlm.nih.gov/22760558/)). Both are too narrow to model.

## Matching to your weight

Offset = learned calories − the model's mean over the same 28 days, added to the awake part. The offset holds
your own BMR, awake factor and logging bias, and the energy your body saves elsewhere when activity rises
(about 28% on average: [Careau 2021](https://doi.org/10.1016/j.cub.2021.08.016)). Days still differ by what
was logged:

| Day | Model | Matched (offset +170) |
|---|---|---|
| Rest | 2,380 | 2,550 |
| Lift | 2,640 | 2,810 |
| Incline walk | 2,810 | 2,980 |

Before learned calories exist, the number says it isn't matched yet. Steady errors (a lift estimate always 20%
high) fold into the offset; only changes in routine show until the next four weeks catch up.

## How accurate it can get

- The four-week level: within about ±130 kcal/day, from the weight trend.
- A day's difference from usual: ±15 kcal for a logged 30-minute treadmill walk, ±40% of a lift session's
  estimate, ±50 kcal for digestion.
- Better needs a lab: a measured resting rate (indirect calorimetry) would replace Mifflin's ±10%.

## The proposal, accepted

1. **Energy v2 formula:** minute rates, BMR-relative METs, the awake term, midpoint digestion, the match to
   learned calories. Replaces Maintenance v1 everywhere it shows.
2. **Logged treadmill sessions:** start and stop, speed and incline segments, LCDA; walking, running and the
   stair climber.
3. **Lift sessions' calories** from the log as above.
4. **With the Watch (not built):** read `physicalEffort` and flights climbed, compare them with the awake factor, and use
   treadmill sessions to fit a personal heart-rate line for other steady cardio (individual calibration
   beats group equations: [Keytel 2005](https://pubmed.ncbi.nlm.nih.gov/15966347/)).

Picked on the mockup: so far today with where the day ends, the weight match as its own row, the parts as a
bar and rows, walk, run and stair climber started beside Start session, a "Held the rails" switch, FlowState's
number for a Watch workout's minutes, and lift calories as a range.
