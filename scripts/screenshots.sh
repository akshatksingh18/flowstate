#!/usr/bin/env bash
# Screenshots the Debug simulator app in demo mode (synthetic data, DemoData.swift), one launch per
# shot, for CI. Run by .github/workflows/ios.yml in parts: each takes every
# SHARDS-th shot from SHARD (1-based), so the list stays in one place.
#   DEVICE_ID  a booted or bootable simulator     APP     the built FlowState.app
#   OUT        where the PNGs go                   SHARD, SHARDS  this runner's part (default 1 of 1)
#   ONLY       optional shot names, space-separated: just those, on one runner (a quick check)
# No HealthKit and no personal data.
set -euo pipefail

: "${DEVICE_ID:?}" "${APP:?}" "${OUT:?}"
shard=${SHARD:-1}
shards=${SHARDS:-1}
only=${ONLY:-}
bundle_id=$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")
out=$OUT
mkdir -p "$out"

# A simulator call that hangs is stopped after its limit, so one stuck launch can't take the whole job.
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }

bar() {
  limit 60 xcrun simctl status_bar "$DEVICE_ID" override --time 20:41 --batteryState charged --batteryLevel 100 \
    --cellularBars 4 --wifiBars 3 || echo "::warning::Using the simulator’s own status bar"
}
# Give the first boot more time than a restart.
limit 720 xcrun simctl bootstatus "$DEVICE_ID" -b
bar
limit 180 xcrun simctl install "$DEVICE_ID" "$APP"
# The app writes this once a launch has settled (DemoReady in DemoPage.swift).
container=$(limit 60 xcrun simctl get_app_container "$DEVICE_ID" "$bundle_id" data)
: "${container:?Missing app data container}"
ready="$container/tmp/demo-ready"
echo "Ready file: $ready"

# A UTC offset that makes it evening, so the demo's today has its food and workout.
offset=$(( (20 - 10#$(date -u +%H) + 35) % 24 - 11 ))
if [ "$offset" -gt 0 ]; then zone="Etc/GMT-$offset"; elif [ "$offset" -lt 0 ]; then zone="Etc/GMT+$((-offset))"; else zone=UTC; fi

launch() { SIMCTL_CHILD_TZ="$zone" limit 60 xcrun simctl launch "$DEVICE_ID" "$bundle_id" -FlowStateDemo YES "$@"; }

# simctl launch may return before the app is on screen. A screenshot of the home screen
# is also a nonempty PNG, so only capture after this launch signals readiness.
settle() {
  local waited=0
  while [ ! -s "$ready" ]; do
    if [ "$waited" -ge 120 ]; then return 1; fi
    sleep 0.25
    waited=$((waited + 1))
  done
  sleep 0.5
}

# Retry the same screen after a stalled launch or capture, including its text size.
content_size=large
restart_device() {
  limit 60 xcrun simctl shutdown "$DEVICE_ID" || true
  limit 300 xcrun simctl bootstatus "$DEVICE_ID" -b
  bar
  limit 60 xcrun simctl ui "$DEVICE_ID" content_size "$content_size"
}

taken=0
timeouts=0
index=0
started=$(date +%s)
shot() {
  local name=$1
  shift
  index=$((index + 1))
  if [ -n "$only" ]; then
    case " $only " in *" $name "*) ;; *) return 0 ;; esac
  else
    [ $(( (index - 1) % shards + 1 )) -eq "$shard" ] || return 0
  fi
  local t0 t1 t2 attempt
  local target="$out/$name.png"
  for attempt in 1 2 3; do
    if [ "$attempt" -eq 3 ]; then
      echo "::warning::Restarting the simulator for $name"
      restart_device
    fi
    t0=$(date +%s)
    limit 30 xcrun simctl terminate "$DEVICE_ID" "$bundle_id" || true
    rm -f "$ready" "$target"
    if ! launch "$@"; then
      echo "::warning::Failed to launch $name on attempt $attempt"
      continue
    fi
    t1=$(date +%s)
    if ! settle; then
      timeouts=$((timeouts + 1))
      echo "::warning::No ready signal for $name on attempt $attempt"
      continue
    fi
    t2=$(date +%s)
    if limit 60 xcrun simctl io "$DEVICE_ID" screenshot "$target" && [ -s "$target" ]; then
      taken=$((taken + 1))
      echo "$name: launch $((t1 - t0))s, ready $((t2 - t1))s ($(cat "$ready")), capture $(( $(date +%s) - t2 ))s"
      return 0
    fi
    echo "::warning::Failed to capture $name on attempt $attempt"
  done
  echo "::error::Missing screenshot $name after three attempts"
  return 1
}

for tab in today train food body trends; do shot "$tab" -FlowStateTab "$tab"; done
# The app's own errors and faults from these launches (demo data only), to explain a blank shot.
limit 45 xcrun simctl spawn "$DEVICE_ID" log show --last 3m --style compact \
  --predicate 'process == "FlowState" AND messageType >= 16' | tail -40 || true
for tab in today train food body trends; do shot "$tab-end" -FlowStateTab "$tab" -FlowStateScroll end; done
for tab in today food; do shot "$tab-middle" -FlowStateTab "$tab" -FlowStateScroll 640; done
shot body-middle -FlowStateTab body -FlowStatePage weekly-change -FlowStateScroll 640
shot train-lifts -FlowStateTab train -FlowStateTrain lifts
shot lifts-end -FlowStateTab train -FlowStateTrain lifts -FlowStateScroll end
shot lifts-muscles -FlowStateTab train -FlowStateTrain lifts -FlowStatePage muscles -FlowStateScroll muscles
shot lifts-strength -FlowStateTab train -FlowStateTrain lifts -FlowStatePage muscles -FlowStateScroll 640
shot today-morning -FlowStateTab today -FlowStateHour 8
shot take-moment -FlowStateTab today -FlowStatePage moment -FlowStateHour 8
shot today-gentle -FlowStateTab today -FlowStatePage gentle -FlowStateHour 18
shot today-busy -FlowStateTab today -FlowStatePage day-busy -FlowStateHour 8
shot today-travel -FlowStateTab today -FlowStatePage day-travel -FlowStateHour 8
shot today-rest -FlowStateTab today -FlowStatePage day-rest -FlowStateHour 8
shot repeat-review -FlowStateTab food -FlowStatePage repeat-review
shot find-answers -FlowStateTab trends -FlowStatePage find-answers
shot food-gentle -FlowStateTab food -FlowStatePage gentle
shot body-gentle -FlowStateTab body -FlowStatePage gentle
shot trends-gentle -FlowStateTab trends -FlowStatePage gentle
shot today-simple -FlowStateTab today -FlowStatePage single-task -FlowStateHour 8
shot today-dates -FlowStateTab today -FlowStatePage day-strip -FlowStateHour 8
shot plan-preview -FlowStateTab today -FlowStatePage schedule-preview -FlowStateHour 8
shot privacy-preview -FlowStateTab today -FlowStatePage privacy-preview -FlowStateHour 8
shot train-short -FlowStateTab train -FlowStatePage short-session -FlowStateHour 8
shot train-finish-by -FlowStateTab train -FlowStatePage finish-by -FlowStateHour 8
shot train-run -FlowStateTab train -FlowStatePage run-plan -FlowStateHour 8
shot food-drafts -FlowStateTab food -FlowStatePage meal-drafts -FlowStateHour 8
shot body-strength -FlowStateTab body -FlowStatePage body-strength -FlowStateHour 8
shot paired-replay -FlowStateTab trends -FlowStatePage paired-replay -FlowStateHour 8
shot score-source -FlowStateTab today -FlowStatePage score-source -FlowStateHour 8
shot today-glance -FlowStateTab today -FlowStatePage glance -FlowStateHour 8
shot today-replay -FlowStateTab today -FlowStatePage replay
shot food-budget -FlowStateTab food -FlowStatePage budget-preview
shot body-progress -FlowStateTab body -FlowStatePage compare-progress
shot today-journal -FlowStateTab today -FlowStatePage journal
shot trends-chart -FlowStateTab trends -FlowStatePage chart
shot body-measures -FlowStateTab body -FlowStatePage measures
shot body-photos -FlowStateTab body -FlowStatePage photos
shot food-nutrition -FlowStateTab food -FlowStatePage nutrition
shot today-plan -FlowStateTab today -FlowStateHour 8 -FlowStatePage score-details -FlowStateScroll plan
shot today-scores -FlowStateTab today -FlowStateHour 8 -FlowStatePage score-details -FlowStateScroll 240
shot today-energy -FlowStateTab today -FlowStatePage energy-details -FlowStateScroll daily-food
shot today-watch -FlowStateTab today -FlowStatePage watch-readings -FlowStateScroll watch
for page in past month week; do shot "today-$page" -FlowStateTab today -FlowStatePage "$page"; done
shot today-early -FlowStateTab today -FlowStateHour 7
shot today-evening -FlowStateTab today -FlowStateHour 20
shot today-logged -FlowStateTab today -FlowStateHour 7 -FlowStatePage usual.breakfast
shot siri-card -FlowStateTab today -FlowStateHour 7 -FlowStatePage siri-card
shot food-fill -FlowStateTab today -FlowStateHour 7 -FlowStatePage meal-fill
shot body-weigh -FlowStateTab today -FlowStatePage weight
shot food-empty-day -FlowStateTab food -FlowStateHour 7
shot food-copy-day -FlowStateTab food -FlowStateHour 7 -FlowStatePage copy-day
shot food-month -FlowStateTab food -FlowStatePage food-month
shot notifications -FlowStateTab today -FlowStatePage notifications
shot today-bell -FlowStateTab today -FlowStatePage notifications-new
for page in backup backup-password; do shot "$page" -FlowStateTab today -FlowStatePage "$page"; done
shot settings-backup -FlowStateTab today -FlowStatePage settings -FlowStateScroll backup
shot today-reminder-stopped -FlowStateTab today -FlowStatePage reminder-stopped
shot food-session -FlowStateTab food -FlowStatePage session
shot settings -FlowStateTab today -FlowStatePage settings
shot health-report -FlowStateTab today -FlowStatePage health-report
shot report-preview -FlowStateTab today -FlowStatePage report-preview
shot app-status -FlowStateTab today -FlowStatePage app-status
for page in reminder reminder-sheet; do shot "today-$page" -FlowStateTab today -FlowStatePage "$page"; done
shot food-burned -FlowStateTab food -FlowStatePage nutrition -FlowStateScroll burned
shot food-protein -FlowStateTab food -FlowStatePage nutrition -FlowStateScroll protein
shot food-water -FlowStateTab food -FlowStateScroll water
shot food-bank -FlowStateTab food -FlowStateScroll bank
for page in treadmill treadmill-done lift-summary lift-share; do shot "$page" -FlowStateTab train -FlowStateTrain lifts -FlowStatePage "$page"; done
for page in cut cut-how; do shot "body-$page" -FlowStateTab body -FlowStatePage "$page"; done
for page in recovery strain sleep; do
  shot "$page" -FlowStateTab today -FlowStatePage "$page"
  shot "$page-end" -FlowStateTab today -FlowStatePage "$page" -FlowStateScroll end
done
shot recovery-stood-out -FlowStateTab today -FlowStatePage recovery -FlowStateScroll 700
shot heart-alerts -FlowStateTab today -FlowStatePage heart-alerts
shot run -FlowStateTab train -FlowStatePage run
shot train-easy -FlowStateTab train -FlowStatePage training-insights -FlowStateScroll intensity
shot train-history -FlowStateTab train -FlowStatePage workout-history -FlowStateScroll 500
shot train-load -FlowStateTab train -FlowStatePage training-insights -FlowStateScroll load
shot run-share -FlowStateTab train -FlowStatePage run-share
shot sleep-heart -FlowStateTab today -FlowStatePage sleep -FlowStateScroll 900
shot sleep-owed -FlowStateTab today -FlowStatePage sleep -FlowStateScroll 1400
shot month-review -FlowStateTab trends -FlowStatePage month-review
shot year-review -FlowStateTab trends -FlowStatePage year-review
shot tags -FlowStateTab trends -FlowStatePage tags
shot tags-end -FlowStateTab trends -FlowStatePage tags -FlowStateScroll end
shot today-tagged -FlowStateTab today -FlowStateHour 8 -FlowStatePage night-tags -FlowStateScroll tags
shot tags-middle -FlowStateTab trends -FlowStatePage tags -FlowStateScroll 560
shot problems -FlowStateTab today -FlowStatePage problems
shot today-problem -FlowStateTab today -FlowStateHour 8 -FlowStatePage problem-note -FlowStateScroll end
shot today-whats-new -FlowStateTab today -FlowStateHour 8 -FlowStatePage whats-new -FlowStateScroll end
shot today-whats-new-sheet -FlowStateTab today -FlowStateHour 8 -FlowStatePage whats-new-sheet
shot fitness -FlowStateTab train -FlowStatePage fitness
shot today-week-end -FlowStateTab today -FlowStatePage week -FlowStateScroll end
shot run-end -FlowStateTab train -FlowStatePage run -FlowStateScroll end
shot split -FlowStateTab train -FlowStateTrain lifts -FlowStatePage split
shot weigh-ins -FlowStateTab body -FlowStatePage weigh-ins
for tab in train food body; do shot "$tab-how" -FlowStateTab "$tab" -FlowStatePage how; done
shot add-breakfast -FlowStateTab food -FlowStatePage add-breakfast
for page in add-portion add-label add-empty-portion usual-portion; do shot "$page" -FlowStateTab food -FlowStatePage "$page"; done
for page in add-two add-sentence add-question add-usda recipe portion; do shot "$page" -FlowStateTab food -FlowStatePage "$page"; done
shot siri-food -FlowStateTab today -FlowStateHour 7 -FlowStatePage siri-food
shot session -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session
shot session-later -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-later
shot session-typing -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-typing
shot session-hold -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-hold
shot session-sides -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-sides
shot session-stalled -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-stalled
shot session-edit -FlowStateTab train -FlowStateTrain lifts -FlowStatePage edit-session
shot session-past -FlowStateTab train -FlowStateTrain lifts -FlowStatePage past-session
shot session-swap -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-swap
shot food-check-in-how -FlowStateTab food -FlowStatePage check-in-how
shot body-waist-how -FlowStateTab body -FlowStatePage waist-how
shot today-way-back -FlowStateTab today -FlowStateHour 8 -FlowStatePage way-back
shot today-way-back-evening -FlowStateTab today -FlowStateHour 19 -FlowStatePage way-back
shot lock -FlowStateTab today -FlowStatePage lock
shot spreadsheet -FlowStateTab today -FlowStatePage spreadsheet
shot settings-privacy -FlowStateTab today -FlowStatePage settings -FlowStateScroll privacy
for tab in today train food body trends; do shot "$tab-empty" -FlowStateTab "$tab" -FlowStateEmpty YES; done
shot lifts-empty -FlowStateTab train -FlowStateTrain lifts -FlowStateEmpty YES
shot body-empty-end -FlowStateTab body -FlowStateEmpty YES -FlowStateScroll end
other=(-FlowStateUnits mi-kJ)
shot settings-plates -FlowStateTab today -FlowStatePage settings -FlowStateScroll plates
shot settings-units -FlowStateTab today -FlowStatePage settings -FlowStateScroll units "${other[@]}"
for tab in today food; do shot "$tab-middle-units" -FlowStateTab "$tab" -FlowStateScroll 640 "${other[@]}"; done
shot food-units -FlowStateTab food "${other[@]}"
shot food-burned-units -FlowStateTab food -FlowStatePage nutrition -FlowStateScroll burned "${other[@]}"
shot food-water-units -FlowStateTab food -FlowStateScroll water "${other[@]}"
shot treadmill-units -FlowStateTab train -FlowStateTrain lifts -FlowStatePage treadmill "${other[@]}"
shot today-end-units -FlowStateTab today -FlowStateScroll end "${other[@]}"
shot train-end-units -FlowStateTab train -FlowStatePage workout-history -FlowStateScroll end "${other[@]}"
shot run-end-units -FlowStateTab train -FlowStatePage run -FlowStateScroll end "${other[@]}"
# Larger text: the phone's setting at its second accessibility size.
content_size=accessibility-large
limit 60 xcrun simctl ui "$DEVICE_ID" content_size "$content_size"
for tab in today train food body trends; do
  shot "$tab-large" -FlowStateTab "$tab"
  shot "$tab-large-end" -FlowStateTab "$tab" -FlowStateScroll end
done
shot lifts-large -FlowStateTab train -FlowStateTrain lifts
shot session-large -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session
for page in treadmill treadmill-done lift-summary lift-share; do shot "$page-large" -FlowStateTab train -FlowStateTrain lifts -FlowStatePage "$page"; done
shot food-burned-large -FlowStateTab food -FlowStatePage nutrition -FlowStateScroll burned
shot food-bank-large -FlowStateTab food -FlowStateScroll bank
for page in recovery sleep settings; do shot "$page-large" -FlowStateTab today -FlowStatePage "$page"; done
for page in reminder reminder-sheet; do shot "today-$page-large" -FlowStateTab today -FlowStatePage "$page"; done
shot today-early-large -FlowStateTab today -FlowStateHour 7 -FlowStateScroll 320
shot food-empty-day-large -FlowStateTab food -FlowStateHour 7 -FlowStateScroll 320
for page in backup backup-password siri-card; do shot "$page-large" -FlowStateTab today -FlowStateHour 7 -FlowStatePage "$page"; done
shot body-cut-large -FlowStateTab body -FlowStatePage cut
shot today-way-back-large -FlowStateTab today -FlowStateHour 8 -FlowStatePage way-back
shot today-whats-new-large -FlowStateTab today -FlowStateHour 8 -FlowStatePage whats-new -FlowStateScroll end
for page in lock spreadsheet; do shot "$page-large" -FlowStateTab today -FlowStatePage "$page"; done
shot lifts-strength-large -FlowStateTab train -FlowStateTrain lifts -FlowStatePage muscles -FlowStateScroll 640
shot run-large-end -FlowStateTab train -FlowStatePage run -FlowStateScroll end
shot fitness-large -FlowStateTab train -FlowStatePage fitness
shot today-week-large -FlowStateTab today -FlowStatePage week
shot add-large -FlowStateTab food -FlowStatePage add-breakfast
for page in add-sentence add-question recipe portion; do shot "$page-large" -FlowStateTab food -FlowStatePage "$page"; done
shot siri-food-large -FlowStateTab today -FlowStateHour 7 -FlowStatePage siri-food
limit 60 xcrun simctl ui "$DEVICE_ID" content_size large

if [ -n "$only" ]; then
  for expected in $only; do
    [ -s "$out/$expected.png" ] || { echo "::error::Missing requested shot $expected"; exit 1; }
  done
fi
echo "Shard $shard of $shards: $taken shots in $(( $(date +%s) - started ))s, $timeouts readiness timeouts"
ls -l "$out"
