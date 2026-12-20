# FlowState experience review

[Try Sage + Daily plan](../mockups/sage-plan.html) · [Explore the three dark designs](../mockups/dark.html) · [Current screens](../design.md) · [Current features](../features.md)

## Design choice

Sage supplies the near-black surfaces, green controls and serif headings. Graphite supplies
the week strip, ordered day and session controls. Keep the five tabs familiar and place
the Recovery dial inside Recovery. The earlier design gave a reading and the next action
equal priority, split schedule changes across pages and sometimes reported different food
allowances for the same day. The selected approach brings these decisions together.
The evidence is source inspection and synthetic simulator examples. No personal health
records, analytics or user study informed the choice.

In [the combined preview](../mockups/sage-plan.html), choose 20 min in Train and check Today. Switch equipment in Edit workout, move the session from the date menu, preview All today in Food, log a recipe and undo it. Try Quiet mode, compare measurements in Body, then open the matched days and replay in Trends. The phones share a fictional day until reset. Compare build 84 uses local simulator images. Device connections, notifications, photo access and restore are illustrative only.

| Direction | What you see first | Best use | What could go wrong |
|---|---|---|---|
| A · Carbon | Black, champagne marks and a single segmented dial | Checking readiness quickly | The score can still dominate the day. Move the dial into Recovery if that feels like a grade. |
| B · Sage | Near-black, soft green and a sleep timeline | Quiet morning check-in | A stage chart needs an explanation. Tap it for stage names, duration and the comparison period. |
| C · Graphite | Charcoal, lilac and the day's schedule | Starting or shortening a session | More rows. Keep the next action prominent and fold completed items together. |

**In the original three designs** Select Sage, switch the accent to Warm white, then compare it with Carbon using that same accent. Switch between Morning, Rest day and Without a Watch. In Graphite, change the duration and start a sample session. In Sage, open Body and hide the weight. In Graphite, open Trends and tap See daily differences. The five tab previews are scrollable, with selected interactions simulated locally. The current comparison is a reconstruction and the Simulator image button opens an original capture when available in this worktree.

## Review the native app

Use [design.md](../design.md) for the implemented flows and [todo.md](../todo.md) for
the checks that still need a device. Compare how many detours each task takes.

| Task | What to look for |
|---|---|
| Open without a Watch | Choose a first task within five seconds. Leave Health setup for later. |
| Get ready to train | Choose 20 minutes and dumbbells, inspect omissions, move the session and confirm the saved routine survives. |
| Check lunch | With a synthetic 2,700 goal, 4 bank adjustment and 1,427 eaten, expect 1,277 remaining wherever shown. Verify undo and a partial log. |
| Understand a change | Trace both weeks to their dates and missing readings. Compare a meal, lift or similar run using the matching rule shown. |
| Return after a break | Start with today. Find earlier entries, replay two days and leave without an accidental backdated log. |
| Review privacy | Check Quiet mode, widget refresh and routine reminders. Preview a backup, cancel and reopen. |

## What the simulator shows

Use these synthetic scenarios from the screenshot workflow. Each capture starts from
a separate fixture. A still image cannot demonstrate persistence or device integration.

- Compare `today-empty`, `today-morning`, `today-dates`, `today-simple` and `today-large`.
  The first task should remain prominent with alerts and larger text.
- Compare `today-busy`, `today-travel`, `today-rest` and `today-gentle` with the
  standard day. Review `take-moment` and the Gentle variants of Food, Body and Trends.
- Inspect `train-finish-by` for the end time and equipment choices. In `session-later`
  check remaining sets and the previous load. Use `repeat-review` for editable portions.
- Check `find-answers` and `today-week` for access to local history and scheduling.
  Compare `settings` with `settings-large` and the individual expanded sections.
- See `today-morning` for a scheduled run, `train` for a carried lift, `plan-preview` for a
  conflict and `session` for the active set. The synthetic week can meet its target early.
  When `train-run` or `train-short` shows Next routine collapsed, check the expanded
  routine, omissions and reset on the phone.
- Compare `today-journal` with `food` and `food-budget`. The adjusted allowance less
  eaten should match the remainder. `food-drafts` shows an unconfirmed meal.
- `add-breakfast`, `add-label`, `add-portion` and `add-empty-portion` show the serving
  reference, package-label editor, portion confirmation and a food without a known serving.
- Compare `body-strength`, `privacy-preview` and `lock`. Review detailed records separately.
- Open `trends`, `paired-replay` and `score-source`. Look for dates, missing values,
  units and the difference between a reading and a calculation.

## Limits

Quiet mode reduces numbers on summaries. It can be timed. Detailed screens,
exported records and previously delivered notifications may still show values. The
separate app lock protects access. Comparisons use saved records. A run close in distance
need not follow the same route, a tag can overlap others, and a missing observation
cannot be treated as zero. Equipment filtering uses exercise metadata and names, so
custom exercise names may require a manual change.

Potential follow-ups include a combined photo and strength export, and matching exact routes. Keep these
separate from evidence of a successful build or phone review.
