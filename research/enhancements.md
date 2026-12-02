# Enhancement research

What FlowState could add next, ranked, with the evidence. Nothing here is accepted scope: each item
needs Akshat's pick and, for a screen, a mockup. Once decided, move an item to
[features.md](../features.md) or to Not recommended here. Study numbers come from paper abstracts
or the linked pages, Nov 2026.

Effort: **S** under a day, **M** one build, **L** several builds. **Now** needs no Watch.

## Recommended order

| # | Item | Why | Effort | Needs |
|---|---|---|---|---|
| 27 | Weekly goal check-in | learned burn and the body goal finally meet | S–M | Now |
| 28 | Swap an exercise for today, notes per exercise | a busy machine or a sore joint no longer breaks the plan | S–M | Now |
| 29 | Waist to height | a body number that beats BMI, from tape already logged | S | Now |
| 30 | A gentle way back | logging fades, and weight rises before people stop | S | Now |
| 31 | Face ID lock, CSV export | photos and weight stay private; the data opens in a spreadsheet | S | Now |
| 4 | Drop-set and superset marks, shorter rests for small lifts | shorter sessions | S–M | Now |
| 5 | Faster food entry | learned calories only work if logging stays easy | M–L | Now |
| 7 | Fitness page: VO2max, heart-rate recovery | read permission already asked, never shown | M | Watch |
| 8 | Sleep regularity index | predicts mortality better than duration | S–M | Watch |
| 9 | Intensity minutes against the WHO target | one number that says enough or not | S | Watch |
| 10 | Run-spike warning | the load rule with large-sample evidence | S | Watch |
| 11 | Vitals out of range | early sign of illness or overload | S | Watch, 14 nights |
| 12 | Daily tags with honest effects | alcohol, caffeine, late meal, sick | M | Watch for effects |
| 13 | Weekly review; sick or rest mode | ties the app together; a streak shouldn't punish rest | M | partly Now |
| 14 | Time in daylight; mood | readable from Health, cheap | S | Watch |
| 15 | iOS 27: Apple's RMSSD and zones | may replace our own beat-to-beat work | M | iOS 27, Xcode 27 |
| 16 | Widgets, Live Activity rest timer | daily convenience | M–L | signing probe |
| 22 | Short session | a busy day becomes 25 minutes, not a miss | S–M | Now |
| 23 | Week plan, runs sent to the Watch | one answer to "what today?" | L | partly Watch |
| 24 | Reminders that log | log from the notification itself | S–M | Now |
| 25 | Weights from a smart scale | no typing | S | a scale that writes to Health |
| 26 | Keep-it-off mode | the months after a cut | S–M | after a cut |

Recommended first: 27, 28 and 29, mocked up in `mockups/goal-swap-waist.html`.

## Now: no Watch needed

**27. Weekly goal check-in.** Once a week, from learned calories and the body goal's rate: "To lose 0.5 kg a
week, eat about 2,150 a day." One tap takes it; nothing changes alone, so "the goal never moves" holds until
Akshat taps. MacroFactor's core loop works the same way (vendor's own description,
[App Store](https://apps.apple.com/app/id1553503471)); goal setting with feedback is among the techniques tied
to more weight loss ([PMC4785735](https://pmc.ncbi.nlm.nih.gov/articles/PMC4785735/)).

**28. Swap and notes.** Swap an exercise for today only (same muscle, its own last time), the plan untouched;
a short note per exercise ("seat 4", "elbow sore") shown at the next session. Exercise notes are among Hevy's
open requests ([AppsHunter](https://appshunter.io/ios/app/hevy/id1458862350)); joint-aware swaps are what
[Liftspan](https://www.producthunt.com/products/liftspan) is built on.

**29. Waist to height.** Waist from the tape, height from Health. Mortality rises 16% per unit of the ratio,
20 studies ([10.1038/s41366-023-01388-0](https://doi.org/10.1038/s41366-023-01388-0)); it screens
cardiometabolic risk better than BMI or waist alone ([PubMed 22106927](https://pubmed.ncbi.nlm.nih.gov/22106927/)).
Show the trend and "under half your height", never a verdict: one cohort put the turning point at 0.58
([PMC12375492](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12375492/)).

**30. A gentle way back.** After 3 days without food, or 7 without a weigh-in, Today offers one tap (copy a
recent day, or the morning weight) and no streak talk. Logging fades in most trials
([PMC6416539](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC6416539/)), and in 1,605 Withings users weight
rose in the weeks before they stopped weighing ([JMIR 2020](https://www.jmir.org/2020/3/e15790/)).

**31. Face ID lock, CSV export.** Face ID before the app or only before photos (`LocalAuthentication`, no
new permission at install). Export food, weights, tape and sets as CSV through the share sheet; the encrypted
backup stays the restore path.

**4. Lifts.**

- Drop and superset marks. Supersets keep volume and adaptations in shorter sessions
  ([10.1007/s40279-025-02176-8](https://doi.org/10.1007/s40279-025-02176-8)).
- Rest: no growth gain past 90 s
  ([10.3389/fspor.2024.1429789](https://doi.org/10.3389/fspor.2024.1429789)), so small lifts can
  default below 150 s.

**5. Food entry.** Barcode, My foods, saved meals and typed meals exist; a generic food needs typing once.

- Bundled USDA search: public domain (CC0), offline, no new request. Foundation Foods is ~6.5 MB of
  JSON; SR Legacy covers more but ended in 2018
  ([FoodData Central](https://fdc.nal.usda.gov/download-datasets)). The download needs approval.
- Nutrition-label scan with Vision's `RecognizeDocumentsRequest`, on the phone; each number is
  confirmed before saving.

**22. Short session.** Pick 20, 30 or 40 minutes: first exercises, fewer sets, the rest not marked missed. A
third of the volume kept strength and size for 16 weeks in younger adults
([PubMed 21131862](https://pubmed.ncbi.nlm.nih.gov/21131862/)).

**23. Week plan.** Days for lifts and runs; a missed day moves, without a word. WorkoutKit puts up to 15
planned workouts in the Watch's Workout app with permission
([WWDC23](https://developer.apple.com/videos/play/wwdc2023/10016/)); free signing untested. Plans of
when and where had a small effect on activity, 0.31
([10.1080/17437199.2011.560095](https://doi.org/10.1080/17437199.2011.560095)).

**24. Reminders that log.** A notification button runs without opening the app, and one kind takes typed text
([Apple](https://developer.apple.com/documentation/usernotifications/declaring-your-actionable-notification-types)).
Off by default.

**25. Smart scale.** `bodyMass` read permission is already granted, but other apps' weights are never
imported. Skip our own samples; ask when a day has two.

**26. Keep-it-off.** A calm zone around the result, a word at 1.4 kg above, act at 2.3 kg, as in a 314-person
trial (search summary only). A UK trial of weighing support alone found no benefit, so promise nothing.

**Also checked, lower:** protein spread across meals (about 0.4 g/kg a meal; total protein matters most,
[PubMed 29497353](https://pubmed.ncbi.nlm.nih.gov/29497353/)); Visual Intelligence pointing at a food to
find it in My foods ([Apple](https://developer.apple.com/documentation/appintents/visual-intelligence)),
free signing untested; reading earlier food from Health that other apps wrote, worth it only if any exists.

## With the Watch

**7. Fitness page.** Each extra MET of fitness: 11–17% lower mortality
([10.1136/bjsports-2023-107849](https://doi.org/10.1136/bjsports-2023-107849)). Slow against fast
heart-rate recovery: hazard ratio 1.68
([10.1161/JAHA.117.005505](https://doi.org/10.1161/JAHA.117.005505)). Show the trend, not the level:
Watch VO2max reads 6 mL/kg/min low with 13.3% error
([10.1371/journal.pone.0323741](https://doi.org/10.1371/journal.pone.0323741)).

**8. Sleep regularity.** The upper four fifths: 20–48% lower mortality, a stronger link than
duration, n=60,977 ([10.1093/sleep/zsad253](https://doi.org/10.1093/sleep/zsad253)). It would join
or replace the Sleep score's consistency part; it is not a bedtime target. Stages stay unscored:
sensitivity is 50–86%, against ≥95% for asleep or awake
([10.3390/s24206532](https://doi.org/10.3390/s24206532)).

**9. Intensity minutes.** WHO: 150–300 moderate or 75–150 vigorous a week, plus strength
([10.1136/bjsports-2020-102955](https://doi.org/10.1136/bjsports-2020-102955)). Strength work of
30–60 min a week: 10–20% lower mortality
([10.1136/bjsports-2021-105061](https://doi.org/10.1136/bjsports-2021-105061)). Steps: 7,000 against
2,000 a day, 47% lower
([10.1016/S2468-2667(25)00164-1](https://doi.org/10.1016/S2468-2667%2825%2900164-1)). Observational.

**10. Run spike.** A run 10–30% past the longest of the last 30 days: injury hazard 1.64 times;
weekly measures did not predict it; 5,205 runners, 588,071 sessions
([10.1136/bjsports-2024-109380](https://doi.org/10.1136/bjsports-2024-109380)). Beside it:
heart-rate drift inside a long run (weak evidence), and Riegel race prediction up to the half
marathon only ([PMC5000509](https://pmc.ncbi.nlm.nih.gov/articles/PMC5000509/)).

**11. Vitals out of range.** A count of inputs outside the personal range, from what Recovery
already stores. Wearable heart rate flagged 63% of COVID cases before symptoms
([10.1038/s41551-020-00640-6](https://doi.org/10.1038/s41551-020-00640-6)). Wording: out of your
range, never sick. SpO2 is ±4%, so it stays context.

**12. Tags.** One tap a day; an effect shows only after enough tagged and untagged nights, with the
count and range. Priors: ~107 mg caffeine wants 8.8 h before bed, 217 mg 13.2 h
([10.1016/j.smrv.2023.101764](https://doi.org/10.1016/j.smrv.2023.101764)), though a trial found
100 mg fine at 4 h ([10.1093/sleep/zsae230](https://doi.org/10.1093/sleep/zsae230)); ~2 drinks cut
REM ([10.1016/j.smrv.2024.102030](https://doi.org/10.1016/j.smrv.2024.102030)); exercise ending
≥4 h before sleep had no effect in 4 million nights
([10.1038/s41467-025-58271-x](https://doi.org/10.1038/s41467-025-58271-x)). Bedtime-to-HRV pairs
stay out.

**13. Weekly review and rest mode.** One page a week: scores, training, food, weight, next week. For
reading, not weight loss: tailored feedback added none in a 502-person trial
([10.2196/38243](https://doi.org/10.2196/38243)).
Rest mode pauses streaks and labels the days, as Gentler Streak does.

**14. Daylight, mood.** `timeInDaylight` and `HKStateOfMind`. Brightest days: hazard ratio down to
0.66; brightest nights: up to 1.34; n=88,905, observational
([10.1073/pnas.2405924121](https://doi.org/10.1073/pnas.2405924121)).

**15. iOS 27.** `heartRateVariabilityRMSSD` and `HKWorkoutZone`. Our RMSSD stays until the two agree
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
- **Auto Refresh:** Impactor (beta) can re-sign from the computer by itself
  ([FAQ](https://impactor.claration.dev/docs/troubleshooting/faq/)); off now. It would end the weekly
  chore with no app code, if it leaves the other sideloaded apps' certificate alone.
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

Items 4, 5, 12 and 16 match what these apps charge for.

## What Apple adds

iOS 27.3, due December 2026, redesigns Health on Apple Intelligence iPhones with Insights, a Health Age and
new Vitals ([MacRumors](https://www.macrumors.com/2026/11/03/ios-27-3-health-app/)), and Fitness gains
Gym Strength ([9to5Mac](https://9to5mac.com/2026/11/23/ios-27-3-adds-new-features-in-six-iphone-apps-details-here/)).
No food diary is reported. Items 7, 11 and 15 wait to see what it covers.

## Not recommended

- **Planning tomorrow's food, shopping list:** mocked up, and Akshat doesn't want it.
- **Apple's on-device model for meals or summaries:** offline and free, but it breaks the no-LLM rule, needs
  an Apple Intelligence iPhone, and the typed-meal rules already read sentences.
- **Water count, movement reminders, SideStore:** the Watch already reminds to stand; SideStore adds
  a second signing setup.
- **Watch energy as maintenance:** 27.96% mean error in a 56-study meta-analysis
  ([10.1038/s41746-025-02238-1](https://doi.org/10.1038/s41746-025-02238-1)).
- **Biological age, energy bank, stress score:** no formula validated from these inputs was found;
  they break Honest numbers.
- **Acute:chronic workload ratio:** no supporting evidence
  ([10.1123/ijspp.2019-0864](https://doi.org/10.1123/ijspp.2019-0864)).
- **Automatic deloads:** a full week off gave no growth gain and less strength
  ([10.7717/peerj.16777](https://doi.org/10.7717/peerj.16777)).
- **Scheduling training by HRV:** small and not significant for VO2max (0.20)
  ([10.3390/ijerph181910299](https://doi.org/10.3390/ijerph181910299)).
- **Running power, vertical oscillation:** no common standard; devices disagree.
- **Scored sleep stages:** see 8.
- **Cloud photo calories, LLM coach:** network and privacy; ruled out in [CLAUDE.md](../CLAUDE.md).
- **Own Watch app, phone GPS, Pushups:** already out in
  [features.md](../features.md#not-at-launch).
