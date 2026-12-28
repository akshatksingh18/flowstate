# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, install, check the changes on the real iPhone, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## The iPhone check

An iteration is finished only when its changes are checked on Akshat's iPhone over USB, with the
build that holds them installed. CI's screenshots use sample data on a simulator, so they miss what
real data, sparse records and a finger show.

1. Read the iphone-control guide on this PC first (`oss-trials/agent-optimization-trial/iphone-testing-trial.md`). Close the
   signing tools only while no job runs, and start them again after.
2. Confirm the build in Settings, App status. Then check each change of the batch: open it, use it, and
   look at it at the top and scrolled.
3. Walk every tab, sheet, menu and expanded row of the areas it touched; every third iteration, of the
   whole app. Tap a row in its middle, not on its words. Look for text under the top bar, pale
   text on a filled button, a sheet with no way out, raw dates or codes, and a claim the data denies.
4. Look only: cancel every sheet. Ask Akshat before anything that logs, starts, deletes, shares or
   changes a setting, and before opening progress photos, notes or the support plan. A session
   starts at one tap on Train.
5. Fix what is found in the same batch, or list it as the next one. A fix is done when it is seen on
   the phone in a newer build. Delete the screenshots: they hold health data.

## Done (builds 63–70)

Each item is in features.md; the iteration's commit holds its detail.

- **Iteration 1 (build 63):** quick add on the add-food sheet; Today's food note against midnight;
  clearer bank, Strain caption and 7-day strip wording.
- **Iteration 2 (build 64):** favorites (swipe, form switch, ★ in My foods); quick add from the
  search field; Add again today.
- **Iterations 3, 6, 9 and 12 (consolidation):** files kept under 500 lines (`FoodAddMeal.swift`,
  `DemoMode.swift`, `LiftSplit.swift`), docs under 95% of their budgets, done iterations folded
  here, Weekly change's dates every third week again (all 12 ran together), phone checks in build
  order.
- **Iteration 4 (build 65):** Strain to aim for on Today's plan; log the sets left as shown; CI in
  parallel jobs (setup.md).
- **Iteration 5 (build 66):** steps by hour on Strain; one more rep before more load.
- **Iteration 7 (build 67):** a lift footer says when an exercise stalled (no new best in 3
  sessions) and why the first set offers one more rep.
- **Iteration 8 (build 68):** body fat from a smart scale on Body, as a 12-week direction only.
- **Iteration 10 (build 69):** keeping it off after a cut, in STOP Regain's zones (Wing 2006).
- **Iteration 11 (build 70):** a warm-up ramp of 6 reps at 40% and 80% when last time had none
  (Ribeiro 2020).

Checked and already built, so not batched: rest or sick days, usual foods by meal, sets per muscle,
Today's plan from Recovery, moods, tags against Recovery, last time's load. Bevel's timeline and
training calendar wait on the week plan (research item 23); MacroFactor's AI logging is AI.

## Iteration 13: steps at 7,000 (feature iteration, build 71)

Research: Hevy, Strong and Bevel shipped nothing new in lift logging this month that FlowState
lacks. A 2025 review of 57 studies ([Ding 2025](https://pubmed.ncbi.nlm.nih.gov/40713949/)) found
the risk of death 47% lower at 7,000 steps than at 2,000, with little more gained past it. Trends
showed steps with no reference, so the footer now counts the days at 7,000 or more, as a fact
rather than a target or a streak.

- [x] **Steps at 7,000:** Trends' Steps footer says on how many of the shown days steps reached
  7,000, and why that number.

## Iteration 14: the weekend shift (feature iteration, build 72)

Research: Sleep shows regularity night to night but not the weekly pattern behind much of it.
Social jetlag, the later middle of sleep on free days, went with a larger waist in a review of 27
studies ([Zhang 2022](https://doi.org/10.3389/fendo.2022.1008820)) and more overweight in one of
43 ([Obes Rev 2024](https://pubmed.ncbi.nlm.nih.gov/38072635/)); both observed, so it is a line of
context, not a score.

- [x] **Weekend shift:** Sleep's Sleep times panel says how much later the middle of weekend nights
  sits than weeknights' over 4 weeks, with the waist finding from an hour.

## Iterations 16–18: Akshat's list (builds 73 and on)

Akshat asked for blood pressure, the week plan, widgets with a lock-screen rest timer, a clear
"eat this much today for your deficit" number and research on the Watch's workout calories. Their
results are checked on the phone (todo.md).

- [x] **What to eat today** (build 73): Today's Food says the midnight burn less the body goal's
  rate at 7,700 kcal per kg, and how far today's food is from it.
- [x] **Blood pressure** (build 73): a cuff's readings on Body, 4 weeks averaged in the AHA/ACC
  categories ([2025 guideline](https://doi.org/10.1161/CIR.0000000000001356)).
- [x] **Week plan** (build 74): lift and run days in Settings, Today's line with a missed day carried,
  runs sent to the Watch's Workout app through WorkoutKit.
- [x] **Widgets and the lock-screen rest timer** (build 74), in the one IPA from build 100.
- [x] **Watch calories** research in calories.md: accuracy by workout type and how to set up the Watch.
- [x] **Docs consolidation:** the code map in code-map.md (folder by folder, every file), the lift
  and Body rules in lifts-and-body.md, the mockup index in mockups/CLAUDE.md.

## Iteration 24: from Call It Training (build 77)

The lift-log ideas from Call It Training (research/enhancements.md, now built) and ready-made splits
that need no import; options 1A–4A of mockups/lift-library.html.

- [x] **Starter splits** (4A): four templates on the Split page, one the 5-day Upper/Lower on
  machines and cables; adding one can set the week plan's lift days.
- [x] **Rest past its end** (1A), **exercise library** (3A) and **merge exercises** (2A).

## Iteration 25: WHOOP's saved foods (build 78)

- [x] **Import foods from WHOOP** (mockups/whoop-foods.html 1A, 2A): Settings reads WHOOP's database
  export and adds its saved foods to My foods with the five nutrients; meals and the diary stay out.
- [x] **Launch fix** (build 79): build 78 showed black and was killed at launch, because 13 demo
  pages doubled Today's type each; the demo checks now sit inside their modifiers.
- [x] **WHOOP's own units** (build 80): a food WHOOP counted in links or scoops was read per 100 g
  (11,000 kcal); since build 81 it comes in by weight, with WHOOP's measures ("1 scoop = 29 g",
  "1 link = 71 g") as its own units.

## Iteration 26: from the WHOOP app (build 81)

Built without mockups at Akshat's word. A day timeline was left out: its parts already have pages.

- [x] **A food's own units:** up to 2 per food (a scoop of 29 g); the amount sheet switches between
  grams and them, and an entry keeps the unit it was logged in. WHOOP's measures become them on
  import, and a food counted in links comes in by weight.
- [x] **What's left:** a fourth amount on today's sheet that fits the calories left.
- [x] **Rest days in a streak:** up to 2 missed days in any 7 keep a run.
- [x] **Food's week strip and month:** a dot for a day with food, a ring for one without.
- [x] **Notifications:** every one sent in the last 90 days, behind Today's bell.
- [x] **What stood out** on Recovery: the last 30 nights' runs out of range, busy nights and alerts.

## Iteration 27: the calorie bank (build 82)

Akshat's request.

- [x] **Calorie bank card** on Food: what's banked since the week's first day, and Over N days or
  All today, the whole bank on one day.
- [x] **A goal under BMR is kept:** the bank's floor is the lower of BMR and the goal.
- [x] **Starter splits** pre-fill the lift days from Settings.

## Iteration 28: the whole app on the iPhone

Every reachable screen of build 94 walked on the phone, then every button of build 95 tried on a
second iPhone with made-up data. The fixes are in builds 95 and 96, and the open rows need data or a person the spare iPhone doesn't have.

- [ ] **Rows take a tap anywhere** (checked on Food and Train; the spare had no Steps row): Steps, Log food and other rows answered only on their words; Steps'
  middle folded the section above it.
- [ ] **Filled buttons are readable:** seven had pale text on the light accent; `check-docs.py` now fails on one.
- [ ] **Weekly change** compares only with the week just before, so a gap of months is no longer one bar.
- [x] **A way out:** Discard on a treadmill session, Cancel on the weigh-in sheet, and the session page
  closes after its summary instead of staying blank.
- [x] **Top of the page:** Body, Trends and Train no longer show text through the bar; search fields always show.
- [ ] **Plain words** (dates and renewal checked; there was no problem report to read): dates and times read "Today at 18:22", problem reports say what iOS did, and
  renewal names IPA Installer.
- [x] **Nothing typed is lost:** a swipe down no longer closes a form you typed in; Cancel does, without asking.
- [ ] **Everything can be undone** (goals and a saved food are checked; tape sessions and a recipe aren't): tape sessions can be corrected or deleted, a saved food or recipe
  deleted from its own page, and a calorie or body goal removed.
- [x] **Bigger tap areas:** small text buttons take a 44-point tap, and greyed-out buttons look it.
- [x] **Goal keeps its targets:** on a Partial log day Goal opened blank, so Save would have wiped them; on
  a past day it offered that day's old ones.
- [x] **Only what you log is kept:** looking at a USDA food no longer adds it to My foods.
- [ ] **Lift counts:** drop sets no longer fill the plan and a swap keeps its planned sets (both checked); every
  page says Sick day.
- [ ] **Not testable without the person or a Watch:** Watch data, Face ID lock, sending runs to the
  Watch, reading a real barcode or label, restore and export, widgets.

## Iteration 29: colour and the lift log (build 97)

Akshat asked for more than one dull colour and for the best of StrongSplit and openGym. Phone checks:

- [x] **Colour posters:** each area has its own colour, poster cards and bold headings; the app has an icon.
- [x] **Finished sessions** open to correct, re-date or delete, and a past one can be logged.
- [x] **Timed exercises** log seconds, with a stopwatch.
- [ ] **The vibration** at a hold's target needs a person holding the phone.
- [x] **Muscle picture** above the sets per muscle.

Fixes from that check, in build 98:

- [x] **Add set and Resume** answer anywhere on their row, not only on the words.
- [x] **A set with no load:** a hold or bodyweight set can be corrected with the load left empty, and
  "last 50 s" no longer names a unit. Column headings go when no rows are under them.
- [x] **A Save that can't be used looks it.**
- [x] **The same for Add exercise's Add and a meal item's Done,** found on the phone; they come after build 98.
- [x] **Small ones:** Train's Week plan link is orange, fewer seconds show a real minus, Stop timing keeps
  one spoken name, no drop set after an unweighted hold, the line under the muscle picture is gone.

## Iteration 30: sides, plates and stalls (build 99)

From the StrongSplit and openGym comparison. Checked on the spare iPhone: each side's reps in a session, a
correction, a past session and the split; your own plates changing suggestions and − and +; swap, lighter and
more reps on a stuck lift; Add staying pale until it can be used; the widgets and the rest timer.

Build 100: widgets follow a change made on any page once you leave the app, the medium one has colour bars, the
lock screen plan fits, and the widgets come in the one IPA. On the spare iPhone a meal logged on Food, and its
undo, reached the home and lock screen widgets without opening Today. Build 101 shortens What's new.

## Iteration 31: the rest timer's buttons (builds 102–104)

From the StrongSplit and openGym comparison, plus the rows still open in iterations 28 and 29.

Checked on the spare iPhone:

- [x] **Rest timer on the lock screen:** +15 s and Skip work while it counts down, also with the app closed;
  pressed after the rest ran out, +15 s gives 15 seconds from now (build 103).
- [x] **One timer at a time:** a rest started after the last one ran out takes over its lock-screen card.
- [x] **After the last planned set** the card and alert say "Next: add a set or finish" (build 104).
- [x] **One task today** on Today answers above and below its words (build 104).

Left for the next iteration:

- [ ] **"Rest over" and Done on the card:** iOS didn't redraw it on time, so it stays at 0:00 with +15 s and Skip. The
  alert does arrive on time.
- [ ] **The alert's icon** was blank minutes after an install, though the app's icon is right elsewhere; look again on
  an install a day old.
- [ ] **Discard session's question** in a lift session points at the top of the page, not at its button.
- [ ] **Today's Strain tile** cuts off its caption ("from 60 min of he…") early in the day.
- [ ] **iOS asks whether to keep allowing Live Activities** on the lock screen; the answer is Akshat's.

## Next iterations

A scheduled run on Akshat's PC starts the next iteration on Mondays, Wednesdays and Fridays, one at a time. No build is pushed or staged from the evening of Dec 29, 2026 until
Dec 30's signing renewals are done.

Before a change alters a rule, search the tests for the old behaviour: build 70 first failed on a
test that pinned "no warm-up offer without history".

## Rejected

- Bevel's Biological Age and health records vault, MacroFactor's AI food logging: no validated
  formula for the first, and the rules allow no LLM calls.
- A separate plate calculator: the lift session already names the plates for each set.
- CI: a compile cache (the simulator build takes 1.5 minutes, the Release build is off the critical
  path) and booting the simulator during the build (it slowed the build to 8 minutes).
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
