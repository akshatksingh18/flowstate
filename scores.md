# FlowState scores

Accepted formulas, coded in `Scores/`. Each WHOOP rule was checked against published sources
first; "FlowState's own" marks a rule with no published source, kept for the reason given and
labelled on screen.

**Shared rules**

- Scores read only stored `DailyInputs` (v2 adds walking/running distance and per-minute waking
  heart rate) and the Health profile (date of birth, biological sex, latest height). Each
  carries a `version` and returns a value or what it waits for ("HRV nights: 9 of 14").
- A baseline uses prior days only: median and MAD × 1.4826, falling back to mean and sample SD
  when MAD is 0. Missing inputs drop out; nothing is filled in.

**Recovery (0–100)**, from the main sleep that ended on the day.

- Inputs and weights (FlowState's own; a [2025 review](https://doi.org/10.1515/teb-2025-0001)
  found no composite wearable score validated): ln RMSSD 0.35, sleeping HR 0.25 (lower is
  better), minutes asleep 0.20 (adds at most +1 z, since sleep and HRV overlap), respiratory
  rate 0.12 and wrist temperature 0.08, which count only when they rise, as in illness studies
  ([challenge cohort](https://pmc.ncbi.nlm.nih.gov/articles/PMC8482058)).
- Robust z per input against up to 60 prior nights, usable from 14 (HRV practice uses 40–60
  days: [AIS guide](https://www.ais.gov.au/__data/assets/pdf_file/0013/1130260/HRV-BPG_FINAL.pdf),
  [Plews 2013](https://doi.org/10.1007/s40279-013-0071-8)). z = Σ w·z / Σ w over inputs present;
  score = 100 / (1 + e^−z), display only, so 50 is a usual night.
- Bands: yellow is within ±0.5 z (scores 38–62), green above, red below; WHOOP's 67/34 have no
  source, and smaller changes sit inside the smallest worthwhile change
  ([Buchheit 2014](https://pmc.ncbi.nlm.nih.gov/articles/PMC3936188)).
- Gates: HRV from at least 2 heartbeat series in the main sleep, 14 HRV nights, at least 2
  inputs and weight 0.5. The screen ranks each input's contribution beside the 7-night
  geometric mean RMSSD.

**Strain (0–21)**, FlowState's index, not WHOOP's number.

- Waking heart-rate minutes: each Watch sample outside sleep and naps covers the time to the
  next, at most 10 min (or its own length); a minute counts once 30 s are covered.
- x = (HR − RHR) / (HRmax − RHR), clamped 0–1. RHR is the median sleeping HR of the prior 60
  nights (14 minimum); HRmax is the higher of 208 − 0.7·age
  ([Tanaka 2001](https://doi.org/10.1016/S0735-1097(00)01054-8)) and the highest workout HR over
  today and the prior 180 days.
- Banister load f(x) = x·k·e^(b·x), men k 0.64, b 1.92, women 0.86, 1.67
  ([Morton 1990](https://doi.org/10.1152/jappl.1990.69.3.1171)); its weighting retests poorly
  ([review](https://export.arxiv.org/pdf/2503.14841)), hence "index".
- Net load = Σ max(0, f(x) − f(q)), q the median of the prior 30 days' median waking x (7 days
  with 60 minutes needed), capped at 0.40: the flex-HR idea that light activity barely moves
  heart rate ([Ceesay 1989](https://www.cambridge.org/core/product/identifier/S0007114589000267/type/journal_article)); the cap is our own.
- Strain = 21·ln(1 + 14u) / ln 15, u = min(1, net / 400): FlowState's display calibration, which
  puts WHOOP's anchors (60 min walk, 45 min run, 90 min hard) near 3, 9 and 17. A workout's
  strain uses the same map on its own minutes; net loads add, strains don't. A day needs 60
  measured waking minutes, and the screen shows the count.

**Sleep (0–100)**, Apple's 50/30/20 split ([Apple](https://support.apple.com/guide/watch/apded441a669)).

- Duration 50 × asleep ÷ need. Need = target (8 h default,
  [Watson 2015](https://doi.org/10.5665/sleep.4716)) + ¼ × debt over the prior 7 nights − the
  previous day's naps; repaying slowly matches recovery-sleep studies
  ([Kitamura 2016](https://doi.org/10.1038/srep35812)). Clamped to the National Sleep
  Foundation's "may be appropriate" hours: 6–11 under 26, 6–10 to 64, 5–9 from 65, 6–10 when age
  is unknown ([Hirshkowitz 2015](https://pubmed.ncbi.nlm.nih.gov/29073412/),
  [NSF](https://www.eurekalert.org/news-releases/554948)).
- Consistency 30: full within 15 min of the median onset of the prior 13 nights, none from 150
  min; needs 5 nights, until then the score is the other parts out of 70.
- Interruptions 20: full at 10 min awake or less, none from 70 min. Stages are shown, not
  scored. Needs a Watch main sleep.

**Sleep regularity (−100 to 100)**, the Sleep Regularity Index (Phillips 2017), shown on Sleep,
not scored: the share of minutes in the same state, asleep or awake, at the same clock time on
consecutive days, × 200 − 100, over the 14 nights ending the day. Each night is its main sleep
minute by minute from the previous noon; awake stages and naps count as awake. Needs 7 pairs of
nights in a row. The steadier four fifths had 20–48% lower mortality, a stronger link than duration
([10.1093/sleep/zsad253](https://doi.org/10.1093/sleep/zsad253)).

**Weekend shift** (social jetlag), shown on Sleep, not scored: the mean middle of the main sleep on
nights ending Saturday or Sunday minus that of the other nights, over the 28 nights ending the day;
needs 4 weekend and 8 weekday nights. Under 15 minutes reads as the same. From an hour later it adds
that a review of 27 studies linked large social jetlag with a 0.8 cm larger waist
([Zhang 2022](https://doi.org/10.3389/fendo.2022.1008820)); a 2024 review of 43 found more
overweight (odds 1.20, [Obes Rev](https://pubmed.ncbi.nlm.nih.gov/38072635/)). Both observed.

**Vitals**, on Recovery: sleeping heart rate, HRV (RMSSD, log scale), breathing rate and wrist
temperature against a range of the prior 60 nights' median ± 2 MAD-based spreads (about 19 nights
in 20), from 14 nights, never narrower than ±2 bpm, ±0.1 ln ms, ±0.5 /min, ±0.3 °C. Today says so
when 2 or more are outside, as Apple's Vitals app does. Blood oxygen shows (±1% floor) but never
counts: the Watch reads it to ±4%. Wearable heart rate flagged 63% of COVID cases before symptoms
([10.1038/s41551-020-00640-6](https://doi.org/10.1038/s41551-020-00640-6)). Out of range is never
called illness. Apple Watch's heart alerts (high, low, irregular rhythm) show on Recovery but never
count: FlowState only relays what the Watch sent. **What stood out**, on Recovery, rereads the last 30
nights with these ranges: a counted vital outside on the same side 3 or more nights running, a night
with 2 or more outside, and each day's heart alerts; newest first, at most 8, nothing stored.

**Calories burned (Energy v2, kcal)**, a labelled estimate, so far today and about where today ends; it
moves no goal. Every minute counts once at one rate; evidence and worked numbers:
[calories.md](calories.md).

- Resting rate: Mifflin–St Jeor (closest to measured in adults:
  [Frankenfield 2005](https://pubmed.ncbi.nlm.nih.gov/15883556/)) from the seven-day mean weigh-in and
  the Health profile. Asleep minutes (the Watch's nights, else the sleep target ending 07:00, labelled)
  count at it; awake minutes outside sessions at 1.3 × it (sedentary people live at a PAL of
  1.40–1.69: [FAO](https://www.fao.org/4/Y4249E/y4249e0j.htm)).
- Walking: 0.5 kcal/kg/km above rest for Health's distance outside runs and logged sessions (ACSM;
  leans low: [2020](https://pubmed.ncbi.nlm.nih.gov/32555022/)). Apple walking workouts stay awake
  time with their distance here.
- Runs: their minutes at the resting rate + kg × (0.001 × m run + 0.0045 × m climbed)
  ([Margaria 1963](https://doi.org/10.1152/jappl.1963.18.2.367)); a run's whole distance counts at
  that rate. Other Apple workouts: their minutes at the resting rate + Apple's active energy.
- Logged treadmill: walking by the Load Carriage Decision Aid, most accurate uphill in an independent
  test ([Looney 2019](https://doi.org/10.1249/MSS.0000000000002002),
  [Cruz & Yang 2022](https://doi.org/10.1371/journal.pone.0267120)); running by ACSM's equation; the
  stair climber by ACSM's stepping equation at 0.2 m steps (60 a minute ≈ 9 METs). Holding the rails
  takes 16% off a walk at 4% grade to 26% at 12%, none on the flat
  ([Hoover](https://digitalcommons.wku.edu/ijesab/vol9/iss2/31)). Litres of oxygen × 5 kcal.
- Lift sessions: (3.5 + 1.5 × the share of sets for quads, hamstrings, glutes or back) × the resting
  rate, 5.8 when most rests are under a minute
  ([Compendium](https://pacompendium.com/conditioning-exercise/), corrected METs), + 10% of what it adds
  as afterburn; gaps over 5 minutes count as awake time. Shown ±40% on what it adds; heart rate stays
  out ([2024 review](https://doi.org/10.1007/s40279-024-02047-8)). Blend, afterburn and spread are
  FlowState's own.
- A logged session replaces any Apple workout for its minutes. Digestion: 25% of protein, 7.5% of
  carb and 1.5% of fat energy, or 10% when a macro is unknown
  ([Westerterp 2004](https://doi.org/10.1186/1743-7075-1-5)).
- Matched to your weight: learned calories − the model's mean over the whole days they learned from,
  added in proportion to the minutes counted; until they exist the panel says so. By midnight adds the
  rest of today at 1.3 × and the resting rate after the usual bedtime (median of 14 nights), no food.
- Apple's active + basal energy is shown beside, never added: its error ranges from 9.7% to 152% by
  study ([living review](https://doi.org/10.1038/s41746-025-02238-1)). The weekly bank's gap uses the
  matched days; Body's scale check the unmatched ones, since the match comes from the scale.

**Learned calories (kcal/day)**, beside the estimate; it moves no goal itself, the weekly check-in below
suggests one from it.

- Mean calories of the whole days in the four weeks before − the weight trend's least-squares slope ×
  7,700 kcal/kg. Weight alone tells intake change within 132 kcal/day for most people
  ([2015](https://doi.org/10.3945/ajcn.115.111070)). Logs usually run low
  ([59 studies](https://doi.org/10.3389/fendo.2019.00850)), so it is in the log's own calories.
- Needs 21 days from the first weigh-in, 8 weighed days, the newest at most 7 days old, and food on
  75% of days. A day under half the middle day's calories counts as half logged, here and in the cut
  check. The range is ±1.28 standard errors (the slope's, and unlogged days'), at least ±50. These
  gates are FlowState's own.

**The cut check**: one line on Body, from a cut's 15th day; it moves no goal.

- First, losing over 0.7% of body weight a week on the 4-week trend: athletes at 0.7% gained lean mass,
  at 1.4% did not ([2011](https://doi.org/10.1123/ijsnem.21.2.97), small groups). Then protein under
  1.6 g/kg ([levels off at 1.62](https://doi.org/10.1136/bjsports-2017-097608)), then fibre under 25 g
  ([25–29 g](https://doi.org/10.1016/S0140-6736%2818%2931809-9)), each the mean of the newest 14 whole
  days with every value known, rounded as shown.

**The weekly calorie bank**, on Food's This week; it moves no goal.

- Its budget is the sum of each day's goal in the week (the chosen first
  day), the days after today included. A finished day with complete food energy banks its goal minus
  what was eaten. Empty or incomplete days neither bank nor spend. A Partial log also
  stays out of learned maintenance, intake comparisons and the scale check. Days before the first goal
  are left out. Today's allowance is its goal plus the bank spread evenly over the days left
  (or the whole bank: All at once in Settings, or All today on the card for that day only), never
  below the lower of BMR and the goal, so a goal set under BMR is kept; the bank never moves the
  daily goal.
- Beside it, the finished logged days' gap to calories burned, with a kg labelled rough at
  7,700 kcal per kg (3,500 per lb): the rule overstates a lean person's deficit, as lost tissue's
  energy depends on body fat ([Hall 2008](https://pubmed.ncbi.nlm.nih.gov/17848938/)).

**The weekly goal check-in**: one card on Food from the week's first day until answered; the food goal
changes only on Use, and Undo puts it back.

- What the body goal asks: learned calories + its rate × 7,700 kcal/kg ÷ 7 (maintain: rate 0). Within
  100 kcal of the food goal it is on track; otherwise one step toward it of at most 400 kcal, rounded to
  10, never under 1,500, and silent when that leaves no move toward it.
- Needs learned calories, a food goal, and a body goal at least 14 days old (the 4-week trend still
  holds weight from before it), not past its end; a cut or bulk needs its rate. These gates are
  FlowState's own. Goal setting with feedback is among the techniques tied to more weight loss
  ([PMC4785735](https://pmc.ncbi.nlm.nih.gov/articles/PMC4785735/)); MacroFactor's weekly loop works the
  same way ([its own description](https://apps.apple.com/app/id1553503471)).

**Waist to height**: the newest waist at the navel ÷ height from Apple Health, first in Body's
Measurements, with the distance from half the height, the change over 4 weeks and a sparkline.

- Under 0.5 is the common guide; the ratio screens cardiometabolic risk better than BMI or waist alone
  ([PubMed 22106927](https://pubmed.ncbi.nlm.nih.gov/22106927/)), and mortality rises with it across 20
  studies ([10.1038/s41366-023-01388-0](https://doi.org/10.1038/s41366-023-01388-0)). One cohort put the
  turning point at 0.58 ([PMC12375492](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12375492/)), so it
  never gives a verdict.

**Pace at the same heart rate** (`Workouts/`), a labelled estimate: each run's pace scaled to a reference
heart rate (the median run heart rate, nearest 5 bpm) as pace × (HR − rest) / (ref − rest),
weekly means over 8 weeks, shown from 2 weeks. On flat ground running VO2 above rest grows
with speed ([ACSM equation](https://www.depts.ttu.edu/ksm/_documents/grad/acsm_comps/6c-23-2013_HFI_Metabolic_Calculations.pdf)),
and %HRR tracks %VO2R ([Swain & Leutholtz 1997](https://scilit.net/publications/45f098e5d33c41d8d771ea66fe49d00e)).
That study was in cycling, and HRR drifts above VO2R in long efforts
([2014](https://pubmed.ncbi.nlm.nih.gov/24376318/),
[Wynne 2023](https://jcep.kglmeridian.com/downloadpdf/view/journals/ceph/12/3/article-p65.pdf)),
so only 15–90 min runs with 80% heart-rate cover and 20 bpm above rest count; hills and heat
are not corrected.

**Exercise minutes and strength days** (`Workouts/ActivityWeek`), on Train: the week's Apple exercise
minutes (each minute at brisk walking or harder) against WHO's 150, and days with a lift session or a
Health strength workout against 2
([10.1136/bjsports-2020-102955](https://doi.org/10.1136/bjsports-2020-102955)). Vigorous minutes are
not doubled: Apple's minutes don't split intensity.

**Run jumps** (`Workouts/RunJump`): the next run's limit is the longest run of the 30 days before
plus 10%; a run 10% or more past it gets a note on its page. Runs 10–30% past the 30-day longest
came with 1.64 times the injury rate; weekly totals didn't predict it (5,205 runners,
[10.1136/bjsports-2024-109380](https://doi.org/10.1136/bjsports-2024-109380)).

**Daylight**: Health's time in daylight for the day before a night, on Sleep beside its usual range,
as context only. Brighter days and darker nights went with lower mortality in 88,905 people,
observational ([10.1073/pnas.2405924121](https://doi.org/10.1073/pnas.2405924121)).

**Breathing disturbances**: Apple's count an hour of the main sleep (one value a night), on Sleep
against your own usual range (yellow above it), not Apple's elevated threshold, which Apple doesn't
publish as a number. Context, not a diagnosis; Apple's sleep apnoea notification is the alert.

**Walking heart rate**: Apple's daily walking average on Fitness, its 3-month trend read as VO2 max's
(under 1 bpm either way is steady); lower at the same pace usually reads fitter.

**Run page** (`Workouts/RunTrace`): pace every 15 s over a 60 s window (slower than 20 min/km is
stopped); the route's colours are each segment's pace between the run's 10th and 90th percentiles.
Cadence is the Watch's steps over the whole workout per minute. Effort is Apple's 1–10 (Easy 1–3,
Moderate 4–6, Hard 7–8, All out 9–10), yours or else its estimate, shown beside the workout's Strain.

**Strain headline**: the day's Strain against its usual range (the 60 days before, as the charts);
today says "so far".

**Tonight's bedtime** (`Scores/BedtimePlan`): tomorrow's sleep need before the median wake time of
the last 14 Watch nights (5 needed), minus the median time awake in those nights; shown from 18:00.

**Heart rate overnight** (`Scores/NightHeart`): five-minute medians of the Watch's heart rate inside
the main sleep (12 needed) and the lowest. Drinking raised nocturnal resting heart rate about 3 bpm
([Nutrients 17:1470](https://www.mdpi.com/2072-6643/17/9/1470)); nothing is inferred from it.
No study was found on the low's timing.

**Where owed sleep comes from** (`SleepModel.owedNights`): the 7 nights the sleep debt counts, each
asleep minus the target; only shortfalls add up, so the bars below the line sum to the debt.

**Morning note** (`MorningNote`): one local notification for last night, before noon and once a day,
when 2 or more vitals sit outside your range (Today's rule) or sleep fell 1 h or more short of the
night's need; nothing on other nights.

**A lift session's heart** (`Workouts/SessionHeart`): Strain's own load and scale over the session's
minutes, zones as for workouts; 5 samples needed.

**Cardio fitness for your age**: the 25th–75th percentiles of measured treadmill VO2 max by sex and
decade, 20–79, from 7,783 US tests ([10.1016/j.mayocp.2015.07.026](https://doi.org/10.1016/j.mayocp.2015.07.026)),
shown as a band; no percentile is claimed for Apple's estimate.

**Easy and hard running** (`Workouts/RunIntensity`): each stored waking minute inside a run in the 4
weeks to today, under 70% of heart-rate reserve (zones 1–2, Strain's anchors) as easy, the rest harder;
shown from 60 minutes. The 80/20 pattern is a pointer: one trial in 30 recreational runners, 5.0% against
3.6% at 10 km, not significant ([Muñoz 2014](https://pubmed.ncbi.nlm.nih.gov/23752040/)).

**Protein by meal** (`ProteinMeals`): each meal's logged protein against 0.4 g/kg of the 7-day mean
weight, rounded to the gram ([Schoenfeld and Aragon 2018](https://pubmed.ncbi.nlm.nih.gov/29497353/));
needs a weight. The day's total stays the goal.

**Month in review** (`MonthReview`): a finished month's best Sleep score, highest Strain, mean Recovery
with band counts, run distance, lift sets and records, and weight change (the mean of the first 7 days'
weigh-ins against the last 7 days'); a line shows only with its data. **Year in review**
(`YearReview`): Recovery's mean by month (a month needs 10 scored days), the best of those months,
runs, lift sessions and records, the mean night asleep with the Watch and the weight change, to
yesterday for the current year.

**Today's plan** (`TodayPlan`): green "A hard session fits", yellow "Keep it easy or moderate", red
"Rest counts today", with the days from the week's start to yesterday whose Strain was above your
usual range. Word it as a suggestion: HRV-guided plans gave a small VO2max gain over fixed plans
(pooled ES 0.40, [Granero-Gallegos 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7663087/)),
with small performance effects and fewer non-responders
([Flatt and Moya-Ramón 2021](https://pmc.ncbi.nlm.nih.gov/articles/PMC8507742/)).
Strain to aim for (Athlytic's target exertion) comes from your own usual Strain (60 days): its
top half on green, bottom half on yellow, under its low end on red (none when that is 0), with
today's so far against it. It moves nothing and has no evidence beyond the plan's.

**Caffeine and the night** (`TodayModel.caffeineWords`): the time of the day's last food with
caffeine, how long before tonight's bedtime, and the day's mg; no limit is set. In a small lab study
400 mg at 0, 3 and 6 hours before bed all disturbed sleep ([Drake 2013](https://pmc.ncbi.nlm.nih.gov/articles/PMC3805807/)).
At 6 hours before bed it still cut objective sleep by over an hour though sleepers didn't notice.

**Water** (`Food/Water.swift`): the day's glasses added on Food plus other apps' water in Health; no
target. EFSA's adequate intake (about 2.5 L for men, 2.0 L for women) counts water from food too and
assumes moderate heat and activity ([EFSA 2010](https://doi.org/10.2903/j.efsa.2010.1459)), and
measured daily turnover in 5,604 people ran from about 1 to 6 L
([Yamada 2022](https://pmc.ncbi.nlm.nih.gov/articles/PMC9764345/)), so logged drinks can't be set against either.

**Night tags** (`Tags/`): a night's tags belong to the morning it ended. Automatic tags count back from
when the night's sleep began, never from body data, so a night counts whether or not you tapped:
- Late caffeine: caffeine logged within 8 h of bed; ~107 mg wants 8.8 h before bed, 217 mg 13.2 h
  ([10.1016/j.smrv.2023.101764](https://doi.org/10.1016/j.smrv.2023.101764)), though a trial found 100 mg
  fine at 4 h ([10.1093/sleep/zsae230](https://doi.org/10.1093/sleep/zsae230)).
- Late meal: 50 kcal or more (FlowState's own line, so coffee or tea isn't a meal) within 3 h of bed;
  observational only, OR 1.43 for night waking ([PMC7215804](https://pmc.ncbi.nlm.nih.gov/articles/PMC7215804/)).
- Late workout: a workout ending within 4 h of bed; ending 4 h or more before sleep had no effect in
  4 million nights ([10.1038/s41467-025-58271-x](https://doi.org/10.1038/s41467-025-58271-x)).
- Sick day (stored as Ill): Rest mode on the day before or the day. A food tag counts, tagged or not, only on nights with
  food logged the day before; a dropped tag leaves that night.
- Low mood: the day before's State of Mind from Health (its daily mood, else its latest moment) was
  slightly unpleasant or worse in Apple's seven steps (FlowState's own line). It counts only on nights
  whose day before has a log; nothing is inferred.
- Mindful: 5 min or more of mindful sessions in Health the day before (any app; two apps logging one
  sit count it once; FlowState's own line, so a one-minute Breathe doesn't count). It counts only on
  nights whose day before was read. No effect is claimed: mindfulness courses improved self-rated
  sleep against general controls but not sleep-specific treatments in 18 trials
  ([Rusch 2019](https://pubmed.ncbi.nlm.nih.gov/30575050/)) and didn't clearly raise resting HRV in 19
  ([Brown 2021](https://pubmed.ncbi.nlm.nih.gov/33395216/)); neither tests one evening's session.
- Tapped: Alcohol with drinks (~2 drinks cut REM, [10.1016/j.smrv.2024.102030](https://doi.org/10.1016/j.smrv.2024.102030);
  the dose-related link to lower HRV and higher night heart rate is the best evidenced,
  [Nutrients 17:1470](https://www.mdpi.com/2072-6643/17/9/1470)), Travel, Stress and your own.

Effects (`TagEffect`): over 90 nights, the median of tagged nights with Watch data minus the median of
the other nights, for Recovery, HRV, sleeping heart rate and minutes asleep (Watch nights), and for the
day after (the night's own morning), once it is over: its Strain and the kcal logged on a day with food.
Only a night with Watch data counts; the day after alone doesn't. Each side needs 5 nights. "Likely" is the 10th–90th percentile of the difference over 1,000 bootstrap
reshuffles with a fixed seed; a range crossing zero reads "no clear difference". A pattern, not a cause.
Bedtime-to-HRV pairs stay out.

Companions (`TagCompanions`), for a ready tag: another tag, or a Friday or Saturday evening, shows when
it was on at least half of the tag's nights and at least 20 points more often than on the other nights
(FlowState's own lines; a night that can't say, such as a food tag without food logged, counts on
neither side). The tag's nights without the most uneven one are then compared with the other nights by
the same medians and range once they number 5.

**This week's load** (`StrainWeeks`): the mean scored day's Strain over 7 days ending yesterday (5
scored days needed), 8 spans, against the lowest–highest of the 4 before. No risk zone: the
acute-to-chronic ratio doesn't predict injury reliably ([Impellizzeri 2020](https://pmc.ncbi.nlm.nih.gov/articles/PMC7534938/)).
