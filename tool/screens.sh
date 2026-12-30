#!/bin/bash
# Photographs screens of the debug build with a demo profile, never real data.
#   tool/screens.sh DEVICE OUT_FOLDER PROFILE name=route...
# OPTIONS='"light":true' adds options, WAIT is seconds per screen.
# The control file is emptied at the end, so the next start is a normal one.
device=$1; out=$2; profile=$3; shift 3
app=com.mhamara.keeplight
mkdir -p "$out"
file="$(xcrun simctl get_app_container "$device" $app data)/Documents/.demo.json"
mkdir -p "$(dirname "$file")"
order() { echo "{\"profile\":\"$profile\",\"route\":\"$1\"${OPTIONS:+,$OPTIONS}}" > "$file"; }
order "${1#*=}"
xcrun simctl launch --terminate-running-process "$device" $app >/dev/null
sleep "${BOOT:-3}"
for pair in "$@"; do
  order "${pair#*=}"
  sleep "${WAIT:-1.6}"
  xcrun simctl io "$device" screenshot --type=png "$out/$profile-${pair%%=*}.png" >/dev/null 2>&1
done
[ -n "$KEEP" ] || : > "$file"
