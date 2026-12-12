# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Iteration 1: clarity and quick add (feature iteration, build 63, done)

Audit: the demo screenshots read as a user would, against Bevel, WHOOP, Athlytic, Gentler Streak
and MacroFactor. FlowState already covers their main ideas (scores, strain, journal-style tags,
fast food logging), so the gaps are wording that contradicts itself and one missing fast path.

- [x] **Quick add** on the add-food sheet: calories, with optional protein, carbs and fat and a
  name, logged without making a food (MacroFactor's and MyFitnessPal's quick add). Written to
  Health like any entry.
- [x] **Today's food note against midnight:** on today it compares the goal with the calories
  burned by midnight, not so far, which read as "your goal is 1,800 kcal more than you've burned"
  every morning.
- [x] **Food's bank sentence:** "This week's savings raise today to 2,741 kcal" sat under a ring
  still counting down from 2,700; it now says the savings leave room for up to 2,741 today.
- [x] **Strain's caption:** "Run 8.0 of it" reads "8.0 from Run".
- [x] **Train's last 7 days strip:** its last day reads Today, so the rolling strip isn't read as
  the Monday-first week chart below it.

## Iteration 2: favorites and faster repeats (feature iteration, build 64)

From MacroFactor's logger, whose Favorites bar sits above recent foods and logs the saved serving
in one tap. Checked and already built, so left out: rest or sick days (Gentler Streak), usual foods
by meal (MacroFactor's hourly picks), sets per muscle (WHOOP, Hevy), Today's plan from Recovery
(Athlytic, Bevel).

- [ ] **Favorites:** a leading swipe stars a food; starred foods lead the add sheet's Recent page
  at the amount last logged and leave the Recent list.
- [ ] **Favorite switch** in the food form, so a star is found without the swipe.
- [ ] **★ on starred foods** in My foods.
- [ ] **Quick add from the search field:** "450", "450 kcal" or "1900 kJ" offers a quick add,
  filled in, instead of reading a meal.
- [ ] **Add again today** on a logged entry's amount page, the way back to a quick add, which
  isn't in Recent.

## Iteration 3: consolidation (no new features, no new build)

- [ ] **The add sheet split:** the typed meal and quick add's search reading move to
  `FoodAddMeal.swift`, leaving `FoodAddView.swift` at 374 lines, under the 500-line warning.
- [ ] **architecture.md under 95% of its budget:** the weekly bank's formulas move to scores.md,
  which owns formulas; the add sheet's look moves to design.md.
- [ ] **The add sheet's footer** from four sentences to three.

## Next iterations

- Iteration 4 (feature): research first; candidates are a Recovery chart with weekday names
  that read past a single letter, and the backlog in research/enhancements.md.

## Rejected

- A plate calculator: the lift session already names the plates for each set.
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
