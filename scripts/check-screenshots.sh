#!/usr/bin/env bash
# Exercise the real capture loop without an iOS simulator or a clock delay.
set -euo pipefail
export DEVICE_ID=test APP=test ONLY=today-large
OUT=$(mktemp -d)
export OUT
mkdir "$OUT/tmp"
trap 'rm -f "$OUT/tmp/demo-ready" "$OUT/events" "$OUT/today-large.png" "$OUT/settings-units.png" "$OUT/settings-privacy.png" "$OUT/settings-backup.png"; rmdir "$OUT/tmp" "$OUT"' EXIT

plutil() { echo test; }
sleep() { :; }
# Replace the alarm wrapper with a direct call to the simulated command.
perl() { shift 3; "$@"; }
xcrun() {
  case "$2" in
    get_app_container) echo "$OUT" ;;
    status_bar) return 142 ;;
    shutdown) echo reboot >> "$OUT/events" ;;
    ui) echo "$5" >> "$OUT/events" ;;
    launch)
      echo launch >> "$OUT/events"
      if [ "$SCENARIO" = settings ]; then echo "$*" >> "$OUT/events"; fi
      if [ "$SCENARIO" = unready ]; then return 0; fi
      if [ "$SCENARIO" = slow ] && ! grep -qx reboot "$OUT/events"; then return 0; fi
      if ! grep -qx reboot "$OUT/events"; then return 142; fi
      echo ready > "$OUT/tmp/demo-ready" ;;
    io)
      echo capture >> "$OUT/events"
      if [ "$SCENARIO" = empty ]; then : > "$5"; else echo shot > "$5"; fi ;;
  esac
}
export -f plutil sleep perl xcrun
SCENARIO=retry bash scripts/screenshots.sh > /dev/null
test -s "$OUT/today-large.png"
test "$(grep -cx launch "$OUT/events")" -eq 3
test "$(grep -cx accessibility-large "$OUT/events")" -eq 2
: > "$OUT/events"
if SCENARIO=empty bash scripts/screenshots.sh > /dev/null; then
  echo "Empty captures must fail the job" >&2
  exit 1
fi
test "$(grep -cx launch "$OUT/events")" -eq 3
test ! -s "$OUT/today-large.png"
# A launch can succeed without ever putting the app on screen.
: > "$OUT/events"
if SCENARIO=unready bash scripts/screenshots.sh > /dev/null; then
  echo "An unready app must fail the job" >&2
  exit 1
fi
test "$(grep -cx launch "$OUT/events")" -eq 3
test "$(grep -cx capture "$OUT/events" || true)" -eq 0
test ! -e "$OUT/today-large.png"
: > "$OUT/events"
SCENARIO=slow bash scripts/screenshots.sh > /dev/null
test "$(grep -cx launch "$OUT/events")" -eq 3
test "$(grep -cx capture "$OUT/events")" -eq 1
test -s "$OUT/today-large.png"
# The panels are collapsed by default. A fixed scroll offset cannot reveal them.
echo reboot > "$OUT/events"
ONLY="settings-privacy settings-units settings-backup" SCENARIO=settings bash scripts/screenshots.sh > /dev/null
for panel in privacy units backup; do
  test -s "$OUT/settings-$panel.png"
  grep -Fq -- "-FlowStatePage settings -FlowStateScroll $panel" "$OUT/events"
done
echo "Screenshot retry, readiness, missing-file and Settings checks passed"
