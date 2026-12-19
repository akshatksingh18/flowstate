#!/usr/bin/env bash
# Exercise the real capture loop without an iOS simulator or a clock delay.
set -euo pipefail
export DEVICE_ID=test APP=test ONLY=today-large
OUT=$(mktemp -d)
export OUT
mkdir "$OUT/tmp"
trap 'rm -f "$OUT/tmp/demo-ready" "$OUT/events" "$OUT/today-large.png"; rmdir "$OUT/tmp" "$OUT"' EXIT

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
      if ! grep -qx reboot "$OUT/events"; then return 142; fi
      echo ready > "$OUT/tmp/demo-ready" ;;
    io)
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
echo "Screenshot retry and missing-file checks passed"
