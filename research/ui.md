# UI research

How FlowState's screens should read, with the evidence. Nothing here is accepted scope:
Akshat picks, then mockups, then code. New features live in [enhancements.md](enhancements.md).
All 13 items of the first review are built (0.14.0 to 0.18.0). What stays is the evidence that guides
new screens.

Evidence: **A** controlled study or Apple guideline, **B** documented behaviour of another app,
**C** user complaints or a vendor's own claim. Effort: **S** under a day, **M** one build, **L**
several builds.

## What is already right

- **Rings for progress.** Donuts (159 ms) and bars (245 ms) are read faster than radial bars;
  for progress towards a goal, bar and radial both beat text (A:
  [InfoVis 2018](https://www.microsoft.com/en-us/research/uploads/prod/2018/08/GlanceableVis-InfoVis2018.pdf),
  [part-to-whole 2023](https://hal-universite-paris-saclay.archives-ouvertes.fr/LISN/hal-04018448)).
  Smartwatch tests, so a direction, not a proof. Today now shows each score's week as a line, Akshat's
  pick; rings stay for milestones.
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

## Fewer taps

The one-tap list (0.20.0) rests on this; what it does is in [design.md](../design.md#one-tap).

- Logging took 23.2 minutes a day in month 1 of a 24-week programme and 14.6 in month 6 (A,
  observational: [10.1002/oby.22382](https://doi.org/10.1002/oby.22382)).
- People who mostly repeated foods lost 5.9% against 4.3% in 12 weeks, n=112, so a one-tap repeat earns
  its place (A, observational: [10.1037/hea0001591](https://doi.org/10.1037/hea0001591)).
- MacroFactor counts its own logging at 10 actions by search, 6 by multi-add, 6 by scan (C:
  [MacroFactor](https://macrofactor.com/fastest-food-logger/)).

## Design tools

- **Hallmark** (MIT, a user-level agent skill, not in the repo) fits HTML mockups: it deals
  themes, holds a floor and lints the result. A first trial on Today drew six directions on demo
  data: the accepted look with only its floor, Ribbon (scores as lit faders, one amber signal),
  Kiln (serif figures, a heat ramp on Strain only), Sport (a race results sheet, one volt fill),
  Console (Watch readings in blue, your own actions in amber) and Midnight (one large Recovery
  figure, square blue steps). Akshat liked none of them: its themes read as web styles. Its one
  finding in the accepted look still stands: the Food line's middle-dot join.
- **Akshat's brief** after that trial: simple, not too colourful, eye-catching, warm. A second
  trial drawn without Hallmark keeps SF fonts on warm near-black with cream text and one apricot
  accent: Ember (the current layout warmed up), Sunrise (one large glowing Recovery ring over two
  tiles) and Espresso (a soft card per score).
- **Built from the sites:** Akshat wants the design sites to do the work, so a third trial takes
  each palette from a real theme and each score block from a real 21st.dev component: Mocha Mousse
  (21st.dev) with Stats Widget tiles, Astryx's Chocolate (Fraunces headings, caramel accent) with
  a Progress Metric Card area chart, and Claude (21st.dev, terracotta) with Peak Chart cards.
  **unslop** (CC BY 4.0, read by hand, its scripts not run) then polished all three: a 4 px
  spacing grid, semibold for bold, hairline borders, the band as plain accent text, no sparklines
  in stat cards, no glows. It also asks for near-grey app surfaces; that was left to Akshat.
- **Brown ground, tiles not brown:** one colour over the whole page read as dull, so a fourth
  trial mixes a brown ground from one theme with cards from another: Butter's pastel cards with
  dark ink, Chocolate with one light Stats Bento card among Stone graphite ones, Stone's deep
  green, blue and violet tiles with rings, Matcha olive cards with Food as a Donut Chart of meals,
  Claude's near-black cards with an Analytics Bento week chart, and Amber Hearth's orange, teal and
  cream blocks. Butter, Stone and Matcha are Astryx themes.
- **Leading direction: Claude cards + week chart.** Akshat asked for more of it, so six takes
  keep its base and change one thing each: as first drawn, weekday labels with a fill under this
  week, a usual-range band instead of last week, a small week line for every score, a Recovery,
  Strain and Sleep switcher over one chart, and lighter Claude cards on Chocolate's darker ground
  with rounded figures. Akshat liked the labels, the usual range and every score charted, so six
  mixes combine them: the labelled Recovery chart over its usual band with range tracks or banded
  small lines for Strain and Sleep, in one or two cards, and three stacked charts on one shared
  weekday axis. Akshat picked mix 4 (All three) for the whole app; [design.md](../design.md#look) owns
  it and [mockups/today.html](../mockups/today.html) keeps the mixes. The earlier trials' mockups are not kept.
- 21st.dev and Hairline are web-only components and drawings, and Astryx's SwiftUI port is
  experimental: take tokens and patterns from them, adopt no code.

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

Check the built screens again with real Watch data. A workout's
map stays a drawn line: a real one means Apple map tiles, a network request, so ask first.
