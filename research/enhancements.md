# Enhancement research

What FlowState could add next, ranked, with the evidence. Nothing here is accepted scope: each item
needs Akshat's pick and, for a screen, a mockup. Once decided, move an item to
[features.md](../features.md) or to Not recommended here. Study numbers come from paper abstracts
or the linked pages, Nov 2026.

Effort: **S** under a day, **M** one build, **L** several builds. **Now** needs no Watch.

## Recommended order

| # | Item | Why | Effort | Needs |
|---|---|---|---|---|
| 12 | Daily tags with honest effects | alcohol, caffeine, late meal, sick | M | Watch for effects |
| 14 | Mood | readable from Health, cheap | S | Watch |
| 15 | iOS 27: Apple's RMSSD and zones | may replace our own beat-to-beat work | M | iOS 27, Xcode 27 |
| 16 | Widgets, Live Activity rest timer | daily convenience | M–L | signing probe |
| 23 | Week plan, runs sent to the Watch | one answer to "what today?" | L | partly Watch |
| 26 | Keep-it-off mode | the months after a cut | S–M | after a cut |

Recommended next: 12 once real nights fill in; 26 after a cut. A built idea leaves this file:
[features.md](../features.md) says what the app does and [scores.md](../scores.md) holds the evidence.

## Open ideas

- B4 Apple's high, low and irregular rhythm alerts on that day's Recovery, read only.
- B5 Mindful minutes and State of Mind (item 14) on the day, later feeding tags.
- C2 Tags (item 12): start collecting now so effects can show once enough real nights exist.
- **D8 Running form:** power, stride length, ground contact time and vertical oscillation on the run
  page against your last 12 runs; no validation of Apple's figures was found. Waits until real runs
  exist; options in [mockups/next.html](../mockups/next.html).
- **E3 Tags with their effects** (item 12): night-before tags, then your tagged nights against the rest
  once each has 5. Alcohol's dose-related link to lower HRV and higher night heart rate is the best
  evidenced ([Nutrients 17:1470](https://www.mdpi.com/2072-6643/17/9/1470)). Adds data you enter.
- **E4 Mood from Health** (item 14): State of Mind logs beside the scores, never inferred. Needs a new
  Health read permission. Options for E3 and E4 are in [mockups/more.html](../mockups/more.html).
- **F7 Body fat from a smart scale** (S, a new permission): trend only; scales missed DXA fat mass by
  2–4 kg ([JMIR 2021](https://mhealth.jmir.org/2021/4/e22487)). No mockup yet.
- **F8 Last meal before bed** (S): observational only (OR 1.43 for night waking within 3 h,
  [PMC7215804](https://pmc.ncbi.nlm.nih.gov/articles/PMC7215804/)); a tag under item 12, not a rule.
  No mockup yet.

Checked, no action: Apple's watchOS 26 Sleep Score uses the same three factors as ours and no
HealthKit read was found for it or for hypertension notifications; total protein against 1.6 g/kg
([Morton 2018](https://pubmed.ncbi.nlm.nih.gov/28698222/)) is already the cut check's.

## Now: no Watch needed

**23. Week plan.** Days for lifts and runs; a missed day moves, without a word. WorkoutKit puts up to 15
planned workouts in the Watch's Workout app with permission
([WWDC23](https://developer.apple.com/videos/play/wwdc2023/10016/)); free signing untested. Plans of
when and where had a small effect on activity, 0.31
([10.1080/17437199.2011.560095](https://doi.org/10.1080/17437199.2011.560095)).

**26. Keep-it-off.** A calm zone around the result, a word at 1.4 kg above, act at 2.3 kg, as in a 314-person
trial (search summary only). A UK trial of weighing support alone found no benefit, so promise nothing.

**Also checked, lower:** Visual Intelligence pointing at a food to
find it in My foods ([Apple](https://developer.apple.com/documentation/appintents/visual-intelligence)),
free signing untested; reading earlier food from Health that other apps wrote, worth it only if any exists.

## With the Watch

**Left beside the built Watch items** (their rules and sources are in [scores.md](../scores.md)): steps against
mortality (7,000 against 2,000 a day, 47% lower,
[10.1016/S2468-2667(25)00164-1](https://doi.org/10.1016/S2468-2667%2825%2900164-1), observational),
heart-rate drift inside a long run (weak evidence) and Riegel race prediction up to the half marathon
only ([PMC5000509](https://pmc.ncbi.nlm.nih.gov/articles/PMC5000509/)).

**12. Tags.** One tap a day; an effect shows only after enough tagged and untagged nights, with the
count and range. Options in [mockups/tags.html](../mockups/tags.html), waiting on Akshat's picks. Priors: ~107 mg caffeine wants 8.8 h before bed, 217 mg 13.2 h
([10.1016/j.smrv.2023.101764](https://doi.org/10.1016/j.smrv.2023.101764)), though a trial found
100 mg fine at 4 h ([10.1093/sleep/zsae230](https://doi.org/10.1093/sleep/zsae230)); ~2 drinks cut
REM ([10.1016/j.smrv.2024.102030](https://doi.org/10.1016/j.smrv.2024.102030)); exercise ending
≥4 h before sleep had no effect in 4 million nights
([10.1038/s41467-025-58271-x](https://doi.org/10.1038/s41467-025-58271-x)). Bedtime-to-HRV pairs
stay out.

**14. Mood.** `HKStateOfMind`, logged in the Health app or on the Watch; readable, not yet weighed.

**15. iOS 27.** `heartRateVariabilityRMSSD` and `HKWorkoutZone`.
iOS 27 reportedly adds both, in third-party reports only, so check the SDK
([Momentum](https://www.themomentum.ai/blog/apple-watch-series-12-ios-27-rmssd-healthkit),
[Blake Crosley](https://blakecrosley.com/blog/healthkit-ios-27-workout-zones)). Our RMSSD stays until the two agree
on real nights: Watch beat-to-beat intervals carry 1.15% error
([10.3390/s25082380](https://doi.org/10.3390/s25082380)), its ready SDNN 28.9%
([10.3390/s24196220](https://doi.org/10.3390/s24196220)).

## After a signing probe

[Apple's table](https://developer.apple.com/help/account/reference/supported-capabilities-ios) gives
a free account HealthKit, App Groups and Background Modes; not CloudKit, Push, SiriKit, Time
Sensitive Notifications or Journaling Suggestions.

- **Live Activity rest timer, widgets:** Impactor's source registers an App ID and profile per
  extension (one more of ten a week) and renames App Groups with the team ID. Other sideload
  projects disagree on free-account App Groups; a Live Activity needs none. Untested on the phone;
  `check-app.py` rejects extensions and would change.
- **Auto Refresh:** Impactor (beta) can re-sign from the computer by itself: a tick-box set before
  installing ([FAQ](https://impactor.claration.dev/docs/troubleshooting/faq/)); off now. Its docs
  (Dec 2026) don't say what must keep running or whether it touches other apps' certificate. It
  would end the weekly chore with no app code; try it on one install and check the other apps.
- **AlarmKit rest alert:** rings through silent and Focus, but a countdown expects an extension and
  a forum thread reports late alarms on iOS 26.
- **Paid program, $99 a year:** one-year profiles, plus CloudKit, push and Time Sensitive. The fix
  if weekly re-signing becomes the reason the app goes unused.

## Other apps

| App | Price | Has, FlowState lacks |
|---|---|---|
| [Bevel](https://apps.apple.com/app/id6456176249) | $99.99/yr | Energy Bank, Stress, Biological Age, muscle load, journal, photo food |
| [Athlytic](https://apps.apple.com/app/id1543571755) | $29.99/yr | target exertion, journal effects, 24 widgets |
| [Gentler Streak](https://apps.apple.com/app/id1576857102) | $39.99/yr | sick or break status, recaps, Live Activity |
| [Hevy](https://apps.apple.com/app/id1458862350) | $23.99/yr | supersets, drop sets, Live Activity |
| [MacroFactor](https://macrofactor.com/) | not checked | label scan, Live Activity |
| [WHOOP](https://www.whoop.com/us/en/thelocker/2026-whats-new/) | not checked | text journal, per-exercise volume, Healthspan |

Items 12 and 16 match what these apps charge for.

## What Apple adds

iOS 27.3, due December 2026, redesigns Health on Apple Intelligence iPhones with Insights, a Health Age and
new Vitals ([MacRumors](https://www.macrumors.com/2026/11/03/ios-27-3-health-app/)), and Fitness gains
Gym Strength ([9to5Mac](https://9to5mac.com/2026/11/23/ios-27-3-adds-new-features-in-six-iphone-apps-details-here/)).
No food diary is reported. Item 15 waits to see what it covers, and so do the built Fitness page and
vitals.

## Not recommended

- **Planning tomorrow's food, shopping list:** mocked up, and Akshat doesn't want it.
- **Apple's on-device model for meals or summaries:** offline and free, but it breaks the no-LLM rule, needs
  an Apple Intelligence iPhone, and the typed-meal rules already read sentences.
- **Water count, movement reminders, SideStore:** the Watch already reminds to stand; SideStore adds
  a second signing setup.
- **Watch energy as maintenance:** 28% mean error over 56 studies
  ([Ole Miss](https://olemiss.edu/news/2025/06/apple-watch-accuracy-study/index.html)); what to do
  instead is in [calories.md](../calories.md).
- **Biological age, energy bank, stress score:** no formula validated from these inputs was found;
  they break Honest numbers.
- **Acute:chronic workload ratio:** no supporting evidence
  ([10.1123/ijspp.2019-0864](https://doi.org/10.1123/ijspp.2019-0864)).
- **Automatic deloads:** a full week off gave no growth gain and less strength
  ([10.7717/peerj.16777](https://doi.org/10.7717/peerj.16777)).
- **Scheduling training by HRV:** small and not significant for VO2max (0.20)
  ([10.3390/ijerph181910299](https://doi.org/10.3390/ijerph181910299)).
- **Running power, vertical oscillation:** no common standard; devices disagree.
- **Scored sleep stages:** sleep regularity is scored instead ([scores.md](../scores.md)).
- **Apple's Activity rings, noise exposure, ECG:** the Fitness app shows the rings; the rest add
  nothing the scores use.
- **Gait speed from the iPhone:** its survival evidence is in people over 65
  ([JAMA 2011](https://jamanetwork.com/journals/jama/fullarticle/644554)).
- **Cloud photo calories, LLM coach:** network and privacy; ruled out in [CLAUDE.md](../CLAUDE.md).
- **Own Watch app, phone GPS, Pushups:** already out in
  [features.md](../features.md#not-at-launch).
