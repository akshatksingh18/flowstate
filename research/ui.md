# UI research

How FlowState's screens could improve, ranked, with the evidence. Nothing here is accepted scope:
Akshat picks, then mockups, then code. New features live in [enhancements.md](enhancements.md).
Checked Nov 2026 against the demo screenshots and the code of 0.13.1; items 1, 6 (0.14.0), 2 and 3 (0.15.0)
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
| Read one day's value on a chart | not possible | drag |
| Yesterday's Recovery, Strain or Sleep | not possible | 1 swipe or tap |
| Text that follows the phone's text size | 0 of 101 fixed sizes | all reading text |

## Recommended order

| # | Item | Why | Effort | Mockup |
|---|---|---|---|---|
| 4 | Today: one sentence, then rings, less repeat | answers "so what" first | M | yes |
| 5 | Charts you can touch, with your normal range | values and context are hidden now | M | yes |
| 7 | Day navigation on the score pages | only today is visible | M | yes |
| 8 | Colour roles | one green means seven things | S–M | yes |
| 9 | System tab bar | mixed look, missing behaviours | M | yes |
| 10 | Text size and VoiceOver | 1 in 3 users of a step app use larger text | L | layout only |
| 11 | Workout list and run detail | text-only rows, unreadable zones | M | yes |
| 12 | Body: one weight headline | long page, flat sparklines | S–M | yes |
| 13 | Method details behind "How this works" | footnotes under most panels | S | yes |

## 4. Today

- **How others do it:** Oura cut five tabs to three and changes Today through the day
  ([B](https://ouraring.com/blog/new-oura-app-experience)). Gentler Streak, a 2024 Apple Design
  Award winner, turns stats into words first ([B](https://sketch.com/blog/gentler-streak)). Bevel's
  3.3 made rings larger and messages more useful ([B](https://docs.bevel.health/release-notes)). A
  WHOOP user disliked three rings replacing one, and could only reorder the cards below
  ([C](https://www.community.whoop.com/t/is-it-possible-to-customise-homepage-to-show-old-dashboard/8893)).
  Apple asks charts to state their main message in text (A:
  [Charts](https://developer.apple.com/design/human-interface-guidelines/charts)).
- **Proposed:** date, one plain sentence from existing rules ("Recovered. Push day planned; 640 kcal
  and 52 g protein left."), rings, what is next, food left, then the rest. Merge "Eaten, goal and
  burn" with "Food today", which repeat each other. Streaks collapse to one row. Morning shows sleep
  and recovery, evening shows strain and food left. Let Akshat hide and reorder panels.
- **Words must stay gentle and true.** Fake negative sleep feedback worsened daytime functioning in
  63 people with insomnia (A: [sham feedback](https://ora.ox.ac.uk/objects/uuid:fa83bf8c-2e74-4a2d-bb64-3c6ed05a66e2);
  figures from a secondary summary). So: no alarm wording, and a low score always says which input
  caused it.
- **Streaks:** across seven studies, showing a broken streak lowered later engagement, less when it
  could be repaired (A: [J. Consumer Research 2023](https://udspace.udel.edu/items/42ce576b-8e1f-429a-8541-e29e48dbcfbb)).
  Show the best and "4 of 7 this week" instead of a zero.

## 5. Charts

- **Touch:** drag shows day and value (`chartXSelection`). Avoid scroll plus selection on one chart;
  developers report they conflict ([C](https://developer.apple.com/forums/thread/733263)).
- **Normal band:** Apple's Vitals draws each metric against your typical range and counts days
  outside it ([B](https://support.apple.com/120142)). Draw ours from the baselines the scores use.
- **Headline in words** above each chart: "HRV 48, in your usual 42–55"; then average against the
  previous period.
- **Points on the line** for each measured day, with a gap where a day is missing. Same style and
  colour per metric everywhere (A:
  [Charting data](https://developer.apple.com/design/human-interface-guidelines/charting-data)).
- **Trends:** group chips (Sleep, Heart, Activity, Food, Body) so none are cut off; add 1 year.
- **Sleep stages:** four clearly different steps of lightness plus labels on the rows.

## 7. Day navigation

Athlytic keeps a calendar at the top right of Today
([B](https://apps.apple.com/us/app/athlytic-ai-fitness-coach/id1543571755)); one reviewer thought it
had been removed, so make it visible. Proposed: the date under the title opens a month grid; left
and right step a day. Use one control for Today, scores and Food. Days without data say so.

## 8. Colour

- Apple: one colour should not mean different things (A:
  [Color](https://developer.apple.com/design/human-interface-guidelines/color)). Emerald is now the
  accent, Recovery, the good band, food, steps, HRV, weight and streaks.
- Colour-blind simulation (deuteranopia, Machado 2009) of our palette: red and strain orange become
  almost the same (1.06:1 luminance), green and yellow differ by 1.15:1. A band must never be colour
  alone: add the word or a symbol (A:
  [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)).
- Proposed: emerald for controls and Recovery only; food, body and heart each get one hue; bands use
  word plus colour.
- Black stays: small OLED saving, no controlled study found that grey reads better. Check it on the
  phone rather than change it on opinion.

## 9. Navigation bar

The dock is custom blur while toolbar buttons are system glass, so two styles mix.

- **For the system bar:** standard behaviours and accessibility for free, and an accessory slot that
  suits a running session or rest timer (A:
  [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)).
- **Against:** Nielsen Norman Group finds glass bars cramped, hard to read over content and
  unpredictable when they collapse ([expert review](https://www.nngroup.com/articles/liquid-glass/));
  the accessory had bugs in 26.0–26.4, with `isEnabled` reliable from 26.2
  ([forum](https://developer.apple.com/forums/thread/803428)).
- **Recommendation:** system bar, always expanded, no search tab; accessory only while a session
  runs. If the custom dock wins the mockup, make it opaque enough to read.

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

1. Items 4, 5, 7, 8 and 9 together, since they share one look: mocked in
   [daily-look.html](../mockups/daily-look.html), waiting on Akshat's pick.
2. Items 10–13 after real Watch data.
