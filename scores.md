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

**Maintenance (kcal/day)**, a labelled formula estimate; it moves no goal.

- BMR (Mifflin–St Jeor, closest to measured in adults:
  [Frankenfield 2005](https://pubmed.ncbi.nlm.nih.gov/15883556/)) from the seven-day mean
  weigh-in and the Health profile, + walking 0.5 kcal/kg/km of distance outside runs (ACSM; leans
  low: [2020](https://pubmed.ncbi.nlm.nih.gov/32555022/)), + running kg × (0.001 × m run +
  0.0045 × m climbed), about 1 kcal/kg/km
  ([Margaria 1963](https://doi.org/10.1152/jappl.1963.18.2.367)), + digestion: 20% of protein
  and 5% of carb energy, or 5% of the energy when a macro is unknown
  ([Westerterp 2004](https://doi.org/10.1186/1743-7075-1-5)).
- Deviation: HealthKit doesn't split walking inside a run, so a run's whole distance counts at
  the running rate.
- Lifting and other workouts' Apple energy, and Apple's active + basal energy, are shown beside
  it, never added: non-walking activity moves total energy as much as steps do
  ([Ohkawara 2011](https://pmc.ncbi.nlm.nih.gov/articles/PMC3245484)).

**Learned calories (kcal/day)**, beside the formula; it moves no goal itself, the weekly check-in below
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
