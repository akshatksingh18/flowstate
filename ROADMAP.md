# FlowState roadmap loop

The working log of Akshat's continuous improvement loop: audit, plan a batch of 5–8, build,
push, check CI, repeat. Every third iteration is consolidation and polish only, with no new
features. Ideas with evidence live in [research/enhancements.md](research/enhancements.md),
phone checks in [todo.md](todo.md), and what the app does in [features.md](features.md); this
file holds only the loop's batches and its rejected ideas.

## Iteration 1: clarity and quick add (feature iteration)

Audit: the demo screenshots read as a user would, against Bevel, WHOOP, Athlytic, Gentler Streak
and MacroFactor. FlowState already covers their main ideas (scores, strain, journal-style tags,
fast food logging), so the gaps are wording that contradicts itself and one missing fast path.

- [ ] **Quick add** on the add-food sheet: calories, with optional protein, carbs and fat and a
  name, logged without making a food (MacroFactor's and MyFitnessPal's quick add). Written to
  Health like any entry.
- [ ] **Today's food note against midnight:** on today it compares the goal with the calories
  burned by midnight, not so far, which read as "your goal is 1,800 kcal more than you've burned"
  every morning.
- [ ] **Food's bank sentence:** "This week's savings raise today to 2,741 kcal" sat under a ring
  still counting down from 2,700; it now says the savings leave room for up to 2,741 today.
- [ ] **Strain's caption:** "Run 8.0 of it" reads "8.0 from Run".
- [ ] **Train's last 7 days strip:** its last day reads Today, so the rolling strip isn't read as
  the Monday-first week chart below it.

## Next iterations

- Iteration 2 (feature): candidates from the audit, ranked when it starts.
- Iteration 3: consolidation and polish only (clutter on Today, repeated lines, long files).

## Rejected

- A plate calculator: the lift session already names the plates for each set.
- An AI coach or chat: the project rules allow no LLM calls or network beyond the barcode lookup.
