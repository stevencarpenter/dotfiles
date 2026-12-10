#!/usr/bin/env bash

set -euo pipefail

TIME="$(date '+%H:%M:%S %Z')"
DATE="$(date '+%A, %B %d, %Y')"

sketchybar --set clock label="${TIME}"
sketchybar --set calendar label="${DATE}"

case "${SENDER:-}" in
  mouse.entered)
    UTC_TIME="$(TZ=UTC date '+%H:%M:%S UTC')"
    UTC_DATE="$(TZ=UTC date '+%A, %B %d, %Y')"
    sketchybar --set calendar.utc_date label="${UTC_DATE}"
    sketchybar --set calendar.utc_time label="${UTC_TIME}"
    sketchybar --set calendar popup.drawing=on
    ;;
  mouse.exited|mouse.exited.global)
    sketchybar --set calendar popup.drawing=off
    ;;
esac
