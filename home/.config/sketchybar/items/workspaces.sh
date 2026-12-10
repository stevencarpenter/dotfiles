#!/usr/bin/env bash

set -euo pipefail

source "$PLUGIN_DIR/app_badge.sh"

MAX_APPS=5
if [[ -r "$CONFIG_DIR/machine.env" ]]; then
  # shellcheck disable=SC1091
  source "$CONFIG_DIR/machine.env"
fi
read -ra WORKSPACES <<<"${SKETCHYBAR_WORKSPACES:-1 2 3 4 5 6 7 8 9}"

for sid in "${WORKSPACES[@]}"; do
  sketchybar --add item "workspace.$sid" left \
    --set "workspace.$sid" \
      icon="$sid" \
      icon.font="JetBrainsMono Nerd Font:Bold:13.0" \
      icon.color="$GRAY" \
      icon.highlight_color="$GREEN" \
      icon.padding_left=6 \
      icon.padding_right=2 \
      label.drawing=off \
      background.drawing=off \
      click_script="aerospace workspace $sid"

  for i in $(seq 0 $((MAX_APPS - 1))); do
    sketchybar --add item "workspace.$sid.app.$i" left \
      --set "workspace.$sid.app.$i" \
        icon.font="sketchybar-app-font:Regular:14.0" \
        icon.padding_left=2 \
        icon.padding_right=0 \
        label.font="$SKETCHYBAR_WS_BADGE_LABEL_FONT" \
        label.color=$RED \
        label.padding_left=$SKETCHYBAR_WS_BADGE_LABEL_PADDING_LEFT \
        label.padding_right=$SKETCHYBAR_WS_BADGE_LABEL_PADDING_RIGHT \
        label.y_offset=$SKETCHYBAR_WS_BADGE_LABEL_Y_OFFSET \
        label.drawing=off \
        padding_left=0 \
        padding_right=0 \
        click_script="aerospace workspace $sid" \
        drawing=off
  done

  sketchybar --add item "workspace.$sid.end" left \
    --set "workspace.$sid.end" \
      icon.drawing=off \
      label.drawing=off \
      background.drawing=off \
      padding_left=5 \
      padding_right=0 \
      click_script="aerospace workspace $sid"

  sketchybar --add bracket "workspace_bracket.$sid" \
      "workspace.$sid" \
      "workspace.$sid.app.0" \
      "workspace.$sid.app.1" \
      "workspace.$sid.app.2" \
      "workspace.$sid.app.3" \
      "workspace.$sid.app.4" \
      "workspace.$sid.end" \
    --set "workspace_bracket.$sid" \
      background.color="$BG" \
      background.drawing=on \
      background.height=26 \
      background.corner_radius=8
done

sketchybar --add item workspaces.controller right \
  --set workspaces.controller \
    drawing=off \
    updates=on \
    script="$PLUGIN_DIR/aerospace.sh" \
  --subscribe workspaces.controller aerospace_workspace_change front_app_switched
