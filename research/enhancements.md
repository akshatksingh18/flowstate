# Enhancement research

What FlowState could add next, ranked, with the evidence. Nothing here is accepted scope: each item
needs Akshat's pick and, for a screen, a mockup. Once decided, move an item to
[features.md](../features.md) or to Not recommended here. Study numbers come from paper abstracts
or the linked pages, Nov 2026.

Effort: **S** under a day, **M** one build, **L** several builds. **Now** needs no Watch.

## Recommended order

| # | Item | Why | Effort | Needs |
|---|---|---|---|---|
| | Pinned searches | reopen a frequent question | S | Now |
| | Exact workout comparison | compare the same route or routine with clear matching criteria | M | Real sessions |
| 15 | iOS 27: Apple's RMSSD and zones | may replace our own beat-to-beat work | S–M | iOS 27, real nights |

Item 15 waits for iOS 27
nights. A built idea leaves this file:
[features.md](../features.md) says what the app does and [scores.md](../scores.md) holds the evidence.

## From StrongSplit and openGym

Compared Dec 2026 ([strongsplit.com](https://strongsplit.com/),
[openGym](https://github.com/DuarteSantos8/openGym), AGPL-3.0: ideas only, never its code). FlowState already
has splits, supersets, drop sets, warm-up ramps, short sessions, stall notes, swaps, weekly sets per
muscle and the rest timer. Missing here, best first; none is accepted:

1. **Finished sessions:** open, correct and re-date one, and log one done on paper (M).
2. **Timed exercises:** planks, hangs and carries in seconds (M).
3. **Left and right:** reps per side for single-arm and single-leg work (M).
4. **Plates and machine steps you own:** suggested loads you can load (S–M).
5. **Muscle map:** a body lit by this week's sets per muscle (M, a mockup first).
6. **Rest timer on the lock screen:** tick a set, add 15 seconds or skip (S–M, waits on todo.md 3.10).
7. **When a lift stalls:** one tap to swap it, lighten it or aim for more reps; no automatic deload (S).

Smaller: a training year at a glance, a before and after photo slider, a planned backup exercise per
slot. Left out: AI coach, accounts, sync, sharing, Watch rep counting, thousands of animated demos.

## Open ideas

- **D8 Running form:** power, stride length, ground contact time and vertical oscillation on the run
  page against your last 12 runs; no validation of Apple's figures was found. Waits until real runs
  exist; options in [mockups/next.html](../mockups/next.html).

Checked, no action: Apple's watchOS 26 Sleep Score uses the same three factors as ours and no
HealthKit read was found for it or for hypertension notifications; total protein against 1.6 g/kg
([Morton 2018](https://pubmed.ncbi.nlm.nih.gov/28698222/)) is already the cut check's.

## Now: no Watch needed

**Optional review (proposed).** Beyond [Pause and notes](../design.md#take-a-moment),
offer a user-initiated review of explicitly selected context, with sample counts and no predictions.
Any separate export would need explicit controls for sensitive notes.

**Pinned searches (proposed).** Save common questions from [Find answers](../design.md#trends)
and add comparable routes or repeated routines once there are real sessions.

**Also checked, lower:** Visual Intelligence pointing at a food to
find it in My foods ([Apple](https://developer.apple.com/documentation/appintents/visual-intelligence)),
free signing untested; reading earlier food from Health that other apps wrote, worth it only if any exists.

## With the Watch

**Left beside the built Watch items** (their rules and sources are in [scores.md](../scores.md)): steps against
mortality (7,000 against 2,000 a day, 47% lower,
[10.1016/S2468-2667(25)00164-1](https://doi.org/10.1016/S2468-2667%2825%2900164-1), observational),
heart-rate drift inside a long run (weak evidence) and Riegel race prediction up to the half marathon
only ([PMC5000509](https://pmc.ncbi.nlm.nih.gov/articles/PMC5000509/)).

**15. iOS 27.** Both are in the iOS 27 SDK (Xcode 27.2, iOS SDK 27.2, read in CI):
- `HKQuantityTypeIdentifier.heartRateVariabilityRMSSD`: milliseconds, discrete, averaged like
  SDNN; iOS and watchOS 27.0
  ([Apple](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilityrmssd)).
  Neither the SDK nor Apple's page names a Watch model or how often it records.
- Zones: `HKWorkout.zoneGroupsByType` and `zoneGroup(for:)` (also on `HKWorkoutActivity`) give an
  `HKWorkoutZoneGroup`: its `configuration` (`HKWorkoutZoneConfiguration`, source system, user or
  app, `zones` of `HKWorkoutZone` with index, minimum and maximum) and `zoneDurations`, the time in
  each zone. `HKHealthStore.preferredWorkoutZoneConfiguration(for:)` gives the person's own zones.
  All iOS 27.0. HealthKit computes zones for any workout with heart-rate or power samples
  ([Apple](https://developer.apple.com/documentation/healthkit/accessing-workout-zone-data)), so
  the Workout app's runs should carry them; a real run confirms it.
- **Built:** CI builds with Xcode 27.2 on the `xcode-27` image ([setup.md](../setup.md)); the app
  stays on iOS 26. On iOS 27 it asks for Apple's RMSSD and keeps the mean of its readings inside
  the main sleep as `appleOvernightRMSSD` in the daily digest (nil on iOS 26); Diagnostics lists
  ours beside it for 14 nights with the median difference once 5 nights have both. No score,
  baseline or Recovery input reads it. Values appear only on iOS 27 with watchOS 27.
- **Open:** whether Recovery switches to Apple's value, decided after comparing real nights
  (todo.md phase 2); zones are not read.
- Reading zones would take: in `WorkoutDetailReader`, behind `#available(iOS 27, *)`, the heart-rate
  zone group of the `HKWorkout` it already fetches, mapped to plain zone bounds and seconds on an
  optional `WorkoutDetail` field (no new permission); then a comparison with our five
  heart-rate-reserve zones (`WorkoutProgress.zones`) on real runs, since Apple's count and bounds
  may differ, before any screen uses them.

Our RMSSD stays until the two agree on real nights: Watch beat-to-beat intervals carry 1.15% error
([10.3390/s25082380](https://doi.org/10.3390/s25082380)), its ready SDNN 28.9%
([10.3390/s24196220](https://doi.org/10.3390/s24196220)).

## After a signing probe

[Apple's table](https://developer.apple.com/help/account/reference/supported-capabilities-ios) gives
a free account HealthKit, App Groups and Background Modes; not CloudKit, Push, SiriKit, Time
Sensitive Notifications or Journaling Suggestions.

- **Live Activity rest timer, widgets (16):** built into the widgets IPA (build 74); the phone test
  (todo.md 3.10) settles whether free signing takes it.
  - Each extension needs its own App ID; a free account registers 10 a week
    ([Apple forums](https://developer.apple.com/forums/thread/705834)) and AltStore counts one per
    extension ([FAQ](https://faq.altstore.io/altstore-classic/app-ids)).
  - Impactor v2.7.3 (`crates/plume_utils/src/signer.rs`) signs extensions: per bundle it registers an
    App ID (the extension's becomes `<app ID>.<team>.widget`), requests the capabilities in its
    entitlements (App Groups isn't on its free-account blocklist) and fetches a profile. Each
    `group.` name becomes `<group>.<team>`, plus a default group per bundle.
  - A widget runs in its own process, so showing scores needs an App Group container
    ([Apple](https://developer.apple.com/documentation/xcode/configuring-app-groups)). Because of the
    renaming, code reads the granted group from its embedded profile.
  - A Live Activity needs only an `ActivityConfiguration` in the widget extension,
    `NSSupportsLiveActivities` in the app's Info.plist and a local `Activity.request`; push only
    updates it remotely ([Apple](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)).
  - Unknown: whether an extension counts toward the three-app limit (no source says), and whether
    iOS shows a free-signed widget and its group. The test app costs 2 App IDs and a slot;
    FlowState's own widget later adds 1 App ID, and `check-app.py` would allow that extension.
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
| [Call It Training](https://callittraining.app) | free | rest past its end, merge, exercise library and starter splits (all built), program share codes |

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
- **Movement reminders, SideStore:** the Watch already reminds to stand; SideStore adds a second
  signing setup.
- **Watch energy as maintenance:** 28% mean error over 56 studies
  ([Ole Miss](https://olemiss.edu/news/2025/06/apple-watch-accuracy-study/index.html)); what to do
  instead is in [calories.md](../calories.md).
- **Biological age, energy bank, stress score:** no formula validated from these inputs was found;
  they break Honest numbers.
- **Acute:chronic workload ratio:** no supporting evidence
  ([10.1123/ijspp.2019-0864](https://doi.org/10.1123/ijspp.2019-0864)).
- **Program share codes, default RIR on every set** (Call It Training's): codes need a server, against
  the network rule; asking for reps left after a set records what happened instead of an assumed value.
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
