# HealthKit data for FlowState

Temporary research. When phase 1 and the score review are done, move the conclusions into
[architecture.md](../architecture.md) and remove this file. Sources checked 2026-11-28.

## Signing

- Apple's capability table lists **HealthKit as available to free "Apple Developer" accounts**.
  Push notifications, Time Sensitive Notifications and HealthKit Estimate Recalibration are not
  ([Supported capabilities (iOS)](https://developer.apple.com/help/account/reference/supported-capabilities-ios/)).
- Verified by the phase 1 probe: Sideloadly's free profile carries no HealthKit; Impactor
  enables HealthKit and background delivery on the App ID ([setup.md](../setup.md)).

## What the Watch gives us

| Need | HealthKit source | Notes |
|---|---|---|
| Heart rate | `heartRate` samples | Every few minutes at rest, about every second in workouts. Series 12 samples more often (Apple's claim). |
| HRV | `heartRateVariabilitySDNN`; beat-to-beat `HKHeartbeatSeriesSample` | SDNN is a different measure from WHOOP's RMSSD. iOS 27 reportedly adds an RMSSD type (third-party reports only, check in the SDK). Otherwise compute RMSSD from the beat series. |
| Resting HR | `restingHeartRate` | One value a day, from Apple. |
| Respiratory rate, wrist temperature, SpO2 | `respiratoryRate`, `appleSleepingWristTemperature`, `oxygenSaturation` | Overnight values. Check SpO2 availability in the US on the actual watch. |
| Sleep | `sleepAnalysis` categories (core, deep, REM, awake) | Apple's stages; our score derives from them. |
| Steps, distance, energy | `stepCount`, `distanceWalkingRunning`, `activeEnergyBurned`, `basalEnergyBurned` | Read with statistics queries: they deduplicate iPhone and Watch by source priority, which is what avoids double counting. Summing raw samples would double count. |
| Workouts | `HKWorkout`, `HKWorkoutRoute`, workout effort scores | Apple's Workout app records them. |
| VO2 max, HR recovery | `vo2Max`, `heartRateRecoveryOneMinute` | Occasional values. |
| Write back | `dietaryEnergyConsumed`, `dietaryProtein`, `dietaryCarbohydrates`, `dietaryFatTotal`, `dietaryFiber`, `bodyMass` | Need write permission per type. |

## What Apple keeps to itself

None of these are available to apps, so FlowState computes its own:

- **Readiness** (new, Series 12 / Ultra 4 only; 0–10) ([Tom's Guide](https://www.tomsguide.com/wellness/smartwatches/apple-watch-series-12),
  [Sahha](https://sahha.ai/blog/apple-event-2026-health-readiness-labs/)).
- **Sleep Score** (an Apple engineer on the forums: no API) ([forum thread](https://developer.apple.com/forums/thread/800403)).
- Training Load, Vitals and Health Age.

Series 12 overview: [Apple newsroom](https://apple.com/newsroom/2026/09/introducing-apple-watch-series-12-with-the-all-new-health-sensing-system/),
[MacRumors](https://www.macrumors.com/2026/09/09/apple-watch-series-12-announced-all-day-hr-sensor/).
Reported iOS 27 HealthKit additions: [Momentum](https://www.themomentum.ai/blog/apple-watch-series-12-ios-27-rmssd-healthkit),
[Blake Crosley](https://blakecrosley.com/blog/healthkit-ios-27-workout-zones).

## Score inputs

Proposed for review with Akshat before any formula is written. WHOOP's formulas (its
`metrics-map.md` and `packages/analytics/`) are the starting point, adjusted for Watch data.

- **Recovery:** overnight HRV (RMSSD) and resting HR against a rolling personal baseline, plus
  sleep, wrist temperature and respiratory rate deviation. Abstain until the baseline has enough
  nights.
- **Strain:** heart-rate-zone load across the day and workouts. Outside workouts Watch HR is
  sparse, so daytime load is coarser than WHOOP's 1 Hz stream; say so on screen.
- **Sleep:** duration against sleep need, stage balance, interruptions and bedtime consistency.

## Checks still open

- [ ] The RMSSD type and the minimum iOS that has it.
- [ ] How often a Series 12 records HRV and heart rate at rest.
- [ ] Background delivery frequency on the real phone.
- [ ] SpO2 and wrist temperature availability on Akshat's watch.
