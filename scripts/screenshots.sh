#!/usr/bin/env bash
# Screenshots the Debug simulator app in demo mode (synthetic data, DemoData.swift), one launch per
# shot, for CI. Run by .github/workflows/ios.yml on several runners at once: each takes every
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
  xcrun simctl status_bar "$DEVICE_ID" override --time 20:41 --batteryState charged --batteryLevel 100 \
    --cellularBars 4 --wifiBars 3
}
# The first boot on a fresh runner can take several minutes, so it has no limit.
xcrun simctl bootstatus "$DEVICE_ID" -b
bar
xcrun simctl install "$DEVICE_ID" "$APP"
# The app writes this once a launch has settled (DemoReady in DemoPage.swift).
# Without a container path every shot falls back to the fixed wait.
container=$(xcrun simctl get_app_container "$DEVICE_ID" "$bundle_id" data || true)
ready="${container:-/nonexistent}/tmp/demo-ready"
echo "Ready file: $ready"

# A UTC offset that makes it evening, so the demo's today has its food and workout.
offset=$(( (20 - 10#$(date -u +%H) + 35) % 24 - 11 ))
if [ "$offset" -gt 0 ]; then zone="Etc/GMT-$offset"; elif [ "$offset" -lt 0 ]; then zone="Etc/GMT+$((-offset))"; else zone=UTC; fi

launch() { SIMCTL_CHILD_TZ="$zone" limit 60 xcrun simctl launch "$DEVICE_ID" "$bundle_id" -FlowStateDemo YES "$@"; }

# Waits for the ready file, up to the old fixed wait (a pushed page gets time for a retried push),
# then half a second more for the last frame.
settle() {
  local most=8 waited=0
  case "$*" in *FlowStatePage*) most=14 ;; esac
  while [ ! -e "$ready" ]; do
    if [ "$waited" -ge $((most * 4)) ]; then
      fallbacks=$((fallbacks + 1))
      echo "No ready signal after ${most}s"
      return 0
    fi
    sleep 0.25
    waited=$((waited + 1))
  done
  sleep 0.5
}

taken=0
fallbacks=0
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
  taken=$((taken + 1))
  local t0 t1 t2
  t0=$(date +%s)
  limit 30 xcrun simctl terminate "$DEVICE_ID" "$bundle_id" || true
  rm -f "$ready"
  if ! launch "$@"; then
    echo "::warning::Launching $name stalled; trying once more"
    limit 30 xcrun simctl terminate "$DEVICE_ID" "$bundle_id" || true
    rm -f "$ready"
    launch "$@"
  fi
  t1=$(date +%s)
  settle "$@"
  t2=$(date +%s)
  # Xcode 27's simulator can stop answering captures on a page (the weigh-in sheet so far): one
  # retry, then the shot is skipped with a warning so the other shots still run.
  if ! limit 60 xcrun simctl io "$DEVICE_ID" screenshot "$out/$name.png"; then
    echo "::warning::Capturing $name stalled; trying once more"
    sleep 5
    if ! limit 60 xcrun simctl io "$DEVICE_ID" screenshot "$out/$name.png"; then
      echo "::warning::No screenshot of $name: the simulator never answered the capture"
      limit 60 xcrun simctl spawn "$DEVICE_ID" log show --last 2m --style compact \
        --predicate 'process == "FlowState" AND messageType >= 16' | tail -20 || true
      # A fresh boot, so one stuck capture doesn't stall every shot after it.
      limit 60 xcrun simctl shutdown "$DEVICE_ID" || true
      limit 180 xcrun simctl boot "$DEVICE_ID" || true
      limit 300 xcrun simctl bootstatus "$DEVICE_ID" -b || true
      bar || true
    fi
  fi
  echo "$name: launch $((t1 - t0))s, ready $((t2 - t1))s ($(cat "$ready" 2>/dev/null || echo none)), capture $(( $(date +%s) - t2 ))s"
}

for tab in today train food body trends; do shot "$tab" -FlowStateTab "$tab"; done
# The app's own errors and faults from these launches (demo data only), to explain a blank shot.
xcrun simctl spawn "$DEVICE_ID" log show --last 3m --style compact \
  --predicate 'process == "FlowState" AND messageType >= 16' | tail -40 || true
for tab in today train food body trends; do shot "$tab-end" -FlowStateTab "$tab" -FlowStateScroll end; done
for tab in today food body; do shot "$tab-middle" -FlowStateTab "$tab" -FlowStateScroll 640; done
shot train-lifts -FlowStateTab train -FlowStateTrain lifts
shot lifts-end -FlowStateTab train -FlowStateTrain lifts -FlowStateScroll end
shot lifts-muscles -FlowStateTab train -FlowStateTrain lifts -FlowStatePage muscles
shot lifts-strength -FlowStateTab train -FlowStateTrain lifts -FlowStatePage muscles -FlowStateScroll 640
shot today-morning -FlowStateTab today -FlowStateHour 8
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
shot settings-backup -FlowStateTab today -FlowStatePage settings -FlowStateScroll 900
shot today-reminder-stopped -FlowStateTab today -FlowStatePage reminder-stopped
shot food-session -FlowStateTab food -FlowStatePage session
shot settings -FlowStateTab today -FlowStatePage settings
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
for page in add-two add-sentence add-question add-usda recipe portion; do shot "$page" -FlowStateTab food -FlowStatePage "$page"; done
shot siri-food -FlowStateTab today -FlowStateHour 7 -FlowStatePage siri-food
shot session -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session
shot session-typing -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-typing
shot session-swap -FlowStateTab train -FlowStateTrain lifts -FlowStatePage session-swap
shot food-check-in-how -FlowStateTab food -FlowStatePage check-in-how
shot body-waist-how -FlowStateTab body -FlowStatePage waist-how
shot today-way-back -FlowStateTab today -FlowStateHour 8 -FlowStatePage way-back
shot today-way-back-evening -FlowStateTab today -FlowStateHour 19 -FlowStatePage way-back
shot lock -FlowStateTab today -FlowStatePage lock
shot spreadsheet -FlowStateTab today -FlowStatePage spreadsheet
shot settings-privacy -FlowStateTab today -FlowStatePage settings -FlowStateScroll 640
for tab in today train food body trends; do shot "$tab-empty" -FlowStateTab "$tab" -FlowStateEmpty YES; done
shot lifts-empty -FlowStateTab train -FlowStateTrain lifts -FlowStateEmpty YES
shot body-empty-end -FlowStateTab body -FlowStateEmpty YES -FlowStateScroll end
other=(-FlowStateUnits mi-kJ)
shot settings-units -FlowStateTab today -FlowStatePage settings -FlowStateScroll 320 "${other[@]}"
for tab in today food; do shot "$tab-middle-units" -FlowStateTab "$tab" -FlowStateScroll 640 "${other[@]}"; done
shot food-units -FlowStateTab food "${other[@]}"
shot food-burned-units -FlowStateTab food -FlowStatePage nutrition -FlowStateScroll burned "${other[@]}"
shot food-water-units -FlowStateTab food -FlowStateScroll water "${other[@]}"
shot treadmill-units -FlowStateTab train -FlowStateTrain lifts -FlowStatePage treadmill "${other[@]}"
shot today-end-units -FlowStateTab today -FlowStateScroll end "${other[@]}"
shot train-end-units -FlowStateTab train -FlowStateScroll end "${other[@]}"
shot run-end-units -FlowStateTab train -FlowStatePage run -FlowStateScroll end "${other[@]}"
# Larger text: the phone's setting at its second accessibility size.
xcrun simctl ui "$DEVICE_ID" content_size accessibility-large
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
xcrun simctl ui "$DEVICE_ID" content_size large

echo "Shard $shard of $shards: $taken shots in $(( $(date +%s) - started ))s, $fallbacks without a ready signal"
ls -l "$out"
