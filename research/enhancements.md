# Enhancement research

What FlowState could add next, ranked, with the evidence. Nothing here is accepted scope: each item
needs Akshat's pick and, for a screen, a mockup. Once decided, move an item to
[features.md](../features.md) or to Not recommended here. Study numbers come from paper abstracts
or the linked pages, Nov 2026.

Effort: **S** under a day, **M** one build, **L** several builds. **Now** needs no Watch.

## Recommended order

| # | Item | Why | Effort | Needs |
|---|---|---|---|---|
| 1 | Health read load check | a first sync on a new Watch may read ~600k samples | S–M | Now; real proof with the Watch |
| 2 | Backup reminder, signing-expiry alert | the store is one phone; the profile lasts 7 days | S | Now |
| 3 | Maintenance learned from food and weight | cuts the formula's error by half or more | M | Now; 3–4 weeks of logging |
| 4 | Lift upgrades | effort and sets per muscle are missing | M–L | Now |
| 5 | Faster food entry | 3 only works if logging stays easy | M–L | Now |
| 6 | Cut guardrails: loss rate, protein, fiber | small to build, well evidenced | S | Now |
| 7 | Fitness page: VO2max, heart-rate recovery | read permission already asked, never shown | M | Watch |
| 8 | Sleep regularity index | predicts mortality better than duration | S–M | Watch |
| 9 | Intensity minutes against the WHO target | one number that says enough or not | S | Watch |
| 10 | Run-spike warning | the load rule with large-sample evidence | S | Watch |
| 11 | Vitals out of range | early sign of illness or overload | S | Watch, 14 nights |
| 12 | Daily tags with honest effects | alcohol, caffeine, late meal, sick | M | Watch for effects |
| 13 | Weekly review; sick or rest mode | ties the app together; a streak shouldn't punish rest | M | partly Now |
| 14 | Time in daylight; mood | readable from Health, cheap | S | Watch |
| 15 | iOS 27: Apple's RMSSD and zones | may replace our own beat-to-beat work | M | iOS 27, Xcode 27 |
| 16 | Widgets, Live Activity rest timer, Shortcuts | daily convenience | M–L | signing probe |

## Now: no Watch needed

**1. Health read load.** `HealthReader.rawDay` loads every heart-rate sample in a 36 h window and
queries each heartbeat series on its own. At one sample every 5 s that is 17,280 a day, ~600k over
the 35-day first sync, and every changed day is read again. Test with synthetic volume; move heart
rate to per-minute statistics or a streamed reduction, and limit series to the main sleep.

**2. Safety.** Export is manual with no reminder. One local notification when the last backup is
over 14 days old, one the day before the signing profile expires.

**3. Learned maintenance.** Maintenance is formula-only. Intake minus the energy in the weight
trend gives a second estimate, shown beside the formula with a range; the goal never moves by
itself. Body already runs the same sum forwards.

- MacroFactor's own data (748 users): median error 135 kcal/day after 3–4 weeks against 335 for a
  formula; by day 100, 110 against ~300
  ([source](https://macrofactor.com/algorithm-accuracy/), not independent).
- Independent: weight alone estimates intake change within 132 kcal/day for most people, group mean
  within 40, n=140 ([10.3945/ajcn.115.111070](https://doi.org/10.3945/ajcn.115.111070)).
- Logged intake usually runs low across 59 studies
  ([10.3389/fendo.2019.00850](https://doi.org/10.3389/fendo.2019.00850)). A steady bias matters
  less, because the estimate is in the user's own logging units; skipped days do matter, so it
  needs a minimum logged share.
- Watch energy is no substitute: 27.96% mean error in a 56-study meta-analysis, and large and
  inconsistent across 82 studies
  ([10.1038/s41746-025-02238-1](https://doi.org/10.1038/s41746-025-02238-1)).

**4. Lifts.** A set is reps and load today, and the suggestion repeats the last set.

- Reps in reserve per set (optional): matters for growth, not strength
  ([10.1007/s40279-024-02069-2](https://doi.org/10.1007/s40279-024-02069-2)); 1–3 in reserve does
  about as well as failure ([10.3390/muscles5030061](https://doi.org/10.3390/muscles5030061)).
- Weekly sets per muscle, an indirect set counted as half: the best-fitting count in 67 studies and
  2,058 people, with diminishing returns; frequency helps strength only
  ([10.1007/s40279-025-02344-w](https://doi.org/10.1007/s40279-025-02344-w)).
- Estimated 1RM trend, labelled, from sets of 10 reps or fewer; tables from 952 tests in 7,289
  people ([10.1007/s40279-023-01937-7](https://doi.org/10.1007/s40279-023-01937-7)). A real 1RM
  test varies 4.2% ([10.1186/s40798-020-00260-z](https://doi.org/10.1186/s40798-020-00260-z)), so
  smaller changes are noise.
- Double progression: add reps to the top of a range, then load.
- Warm-up, drop and superset marks. Supersets keep volume and adaptations in shorter sessions
  ([10.1007/s40279-025-02176-8](https://doi.org/10.1007/s40279-025-02176-8)); warm-ups must not
  count as sets.
- Rest: no growth gain past 90 s
  ([10.3389/fspor.2024.1429789](https://doi.org/10.3389/fspor.2024.1429789)), so small lifts can
  default below 150 s.

**5. Food entry.** Barcode, My foods and saved meals exist; generic foods need typing.

- Bundled USDA search: public domain (CC0), offline, no new request. Foundation Foods is ~6.5 MB of
  JSON; SR Legacy covers more but ended in 2018
  ([FoodData Central](https://fdc.nal.usda.gov/download-datasets)). The download needs approval.
- Nutrition-label scan with Vision's `RecognizeDocumentsRequest`, on the phone; each number is
  confirmed before saving.
- Copy a meal or yesterday, and the usual foods for this time of day.

**6. Guardrails.** Context, never blocks.

- Loss rate: athletes losing 0.7% of body weight a week gained lean mass (+2.1%); those aiming for
  1.4% did not (−0.2%) ([10.1123/ijsnem.21.2.97](https://doi.org/10.1123/ijsnem.21.2.97)). Deficits
  over ~500 kcal/day stop lean gains ([10.1111/sms.14075](https://doi.org/10.1111/sms.14075)).
- Protein: gains level off at 1.62 g/kg
  ([10.1136/bjsports-2017-097608](https://doi.org/10.1136/bjsports-2017-097608)); lean lifters in a
  cut likely need 2.3–3.1 g per kg of fat-free mass, six small studies
  ([10.1123/ijsnem.2013-0054](https://doi.org/10.1123/ijsnem.2013-0054)).
- Fiber 25–29 g/day ([10.1016/S0140-6736(18)31809-9](https://doi.org/10.1016/S0140-6736%2818%2931809-9));
  the nutrient is already stored.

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

**13. Weekly review and rest mode.** One page a week: scores, training, food, weight, next week.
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
- **Shortcuts (App Intents):** inside the app, no extension. Likely fine, untested.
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
| [Hevy](https://apps.apple.com/app/id1458862350) | $23.99/yr | RPE, supersets, set types, Live Activity |
| [MacroFactor](https://macrofactor.com/) | not checked | learned expenditure, label scan, Live Activity |
| [WHOOP](https://www.whoop.com/us/en/thelocker/2026-whats-new/) | not checked | text journal, per-exercise volume, Healthspan |

Items 3, 4, 5, 12 and 16 match what these apps charge for.

## Not recommended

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
