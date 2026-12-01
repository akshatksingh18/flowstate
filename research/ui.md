# UI research

How FlowState's screens could improve, ranked, with the evidence. Nothing here is accepted scope:
Akshat picks, then mockups, then code. New features live in [enhancements.md](enhancements.md).
Checked Nov 2026 against the demo screenshots and the code of 0.13.1; items 1, 6 (0.14.0), 2, 3 (0.15.0), 4, 5 and 7 to 9 (0.16.0)
were picked and built and are out of this file, as are the measures they closed.

Evidence: **A** controlled study or Apple guideline, **B** documented behaviour of another app,
**C** user complaints or a vendor's own claim. Effort: **S** under a day, **M** one build, **L**
several builds.

## What is already right

- **Rings for the scores.** Donuts (159 ms) and bars (245 ms) are read faster than radial bars;
  for progress towards a goal, bar and radial both beat text (A:
  [InfoVis 2018](https://www.microsoft.com/en-us/research/uploads/prod/2018/08/GlanceableVis-InfoVis2018.pdf),
  [part-to-whole 2023](https://hal-universite-paris-saclay.archives-ouvertes.fr/LISN/hal-04018448)).
  Smartwatch tests, so a direction, not a proof. Keep rings for 0–100 scores, bars to compare days.
- **Contrast.** Every palette colour on every surface measures 5.8:1 or better; Apple asks 4.5:1.
- **A planned set is one tap** (✓ logs the grey values); only a changed set is slow.
- **Meal buckets, missing data shown as missing, inputs shown per score.** Keep.

## Friendly, not intimidating

Akshat's rule: landing on a page, it is clear what it says and what to do. Use this list to judge
every page and mockup.

1. **Four questions per step** (A: [cognitive walkthrough](https://www.nngroup.com/articles/cognitive-walkthroughs/)):
   does the user know the step is needed, see the control, link its label to the result, and see
   progress after? One "no" fails the step.
2. **The place you read is the place you act.** MyFitnessPal's April 2026 redesign put the food
   diary behind "View All" and added taps; users complained of hunting, some left (C:
   [PiunikaWeb](https://piunikaweb.com/2026/04/24/myfitnesspal-new-update-complaints/)). So meals,
   each with its own +, stay on the first screen of Food.
3. **Empty pages** say what will be here, how to fill it, and hold the button that does (A:
   [empty states](https://www.nngroup.com/articles/empty-state-interface-design/)). Never show "no
   data" while data is loading.
4. **No tutorial.** Short tips beside the control, sensible defaults, permission asked when the
   feature needs it (A: [Onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding)).
5. **Two levels at most:** the few frequent things first, the rest one clearly named tap away
   (A: [progressive disclosure](https://www.nngroup.com/articles/progressive-disclosure/)).
6. **Plain words.** Rewriting one health site in plain language raised task success from 46% to 82%
   for weaker readers and from 68% to 93% for strong ones (A, one 2005 study:
   [NN/g](https://www.nngroup.com/articles/writing-for-lower-literacy-users/)). Buttons start with a
   verb; errors sit by the field and say the fix; no "we", "oops" or blame (A:
   [Writing](https://developer.apple.com/design/human-interface-guidelines/writing)).
7. **A word with every number.** Among 303 adults, the plain "low" or "high" label gave the least
   false confidence about blood-test results (A, abstract only:
   [JMIR 2018](https://humanfactors.jmir.org/2018/1/e9/)). People skilled with numbers spotted an
   out-of-range value 77% of the time, others 38% (A:
   [PMC4137189](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC4137189/)).
8. **No scolding.** An analysis of 58,881 posts about five fitness apps found shame over logged
   food and annoyance at prompts (A, observational, summary only:
   [UCL](https://www.ucl.ac.uk/news/2025/oct/emotional-strain-fitness-and-calorie-counting-apps-revealed)).
   Over goal is stated, not warned: no red, no "failed", no nagging.
9. **Less on one screen.** Measured visual complexity explained 40% of how complex people judged
   mobile screens (A: [Miniukovich & De Angeli 2014](https://iris.unitn.it/handle/11572/101623)).
   Wearable users also struggle to turn data into action, so each page ends in one next step.

Why people drop health apps, 209 users: lost motivation 31.6%, missing features 18.7%, not fun
10%, not easy 8.6%; they asked for simpler, less cluttered apps (B:
[2022 survey](https://pmc.ncbi.nlm.nih.gov/articles/PMC8872344/)). Simplicity alone won't keep
anyone; speed of logging and useful feedback must come with it.

## Measured gaps

| Measure | Now | Target |
|---|---|---|
| Text that follows the phone's text size | 0 of 101 fixed sizes | all reading text |

## Recommended order

| # | Item | Why | Effort | Mockup |
|---|---|---|---|---|
| 10 | Text size and VoiceOver | 1 in 3 users of a step app use larger text | L | layout only |
| 11 | Workout list and run detail | text-only rows, unreadable zones | M | yes |
| 12 | Body: one weight headline | long page, flat sparklines | S–M | yes |
| 13 | Method details behind "How this works" | footnotes under most panels | S | yes |

## 10. Text size and VoiceOver

A third of Pedometer++ users run larger text and nearly half as many run smaller; in Widgetsmith 12%
run larger (B: [developer's own data](https://www.david-smith.org/blog/2023/03/03/design-notes-29/)).
Apple asks for 200% enlargement. Move `Theme` to text styles, stack side-by-side rows at large
sizes, give charts an audio description. Akshat can skip most of this for personal use; it matters
for the public foundation.

## 11–13. Workouts, Body, method details

- **Workout list:** sport symbol, name, time, the one number that matters, grouped by week with a
  week total; a month grid of active days. Strava puts map and stats on one page with a toggle
  ([B](https://www.bikeradar.com/news/strava-sticker-stats-spring-2025-updates)).
  A real map means Apple map tiles, a network request: ask first.
- **Heart-rate zones:** five distinct steps from cool to warm with zone numbers.
- **Body:** trend weight, weekly change and goal date as the headline; log button full width;
  measurements that have not changed shrink to one line.
- **Method details:** one "How this works" link per page instead of inline weights and anchors.
  Every score still shows its inputs.

## Not recommended

- Copying WHOOP's or Bevel's look; a mascot; badges, confetti or social features.
- A chat coach, or messages that push every day.
- More home metrics: Oura and WHOOP users ask for choice, not more cards.
- Dashboards of small gauges: circular dashboards read worse under time pressure (A:
  [Frontiers 2025](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2025.1635951/full)).
- Light mode, landscape and iPad layouts for now.

## Limits of this research

Reddit and WHOOP's pages could not be opened, so complaints come from App Store reviews, forums and
quotes in other articles. Vendor speed tests and competitor comparisons are marked C. Scores,
workouts and Body were judged on demo data; check them again with real Watch data.

## Suggested path

1. Items 11 to 13, mocked in [workouts-body.html](../mockups/workouts-body.html), waiting on Akshat's
   pick; then 10 (text size). Check them again with real Watch data.
