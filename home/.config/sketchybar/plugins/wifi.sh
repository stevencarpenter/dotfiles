#!/usr/bin/env bash

set -euo pipefail

PURPLE=0xffd699b6
RED=0xffe67e80

IP="$(networksetup -getinfo Wi-Fi 2>/dev/null \
  | awk '/^IP address:/ && $3 != "none" { print $3; exit }' || true)"

if [ -z "$IP" ]; then
  sketchybar --set "$NAME" icon=󰤭 icon.color=$RED
else
  sketchybar --set "$NAME" icon=󰤨 icon.color=$PURPLE
fi
