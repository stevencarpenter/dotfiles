#!/usr/bin/env bash

set -euo pipefail

if (( BASH_VERSINFO[0] < 4 )); then
  echo "aerospace.sh: needs bash >= 4 (got $BASH_VERSION)" >&2
  exit 1
fi

BG=0xff272e33
BG2=0xff374145
GRAY=0xff7a8478
RED=0xffe67e80
MAX_APPS=5

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/icon_map.sh"
source "$SCRIPT_DIR/app_badge.sh"

machine_env="${CONFIG_DIR:-$HOME/.config/sketchybar}/machine.env"
if [[ -r "$machine_env" ]]; then
  # shellcheck disable=SC1090
  source "$machine_env"
fi
SKETCHYBAR_WORKSPACE_BADGES="${SKETCHYBAR_WORKSPACE_BADGES:-1}"
read -ra WORKSPACES <<<"${SKETCHYBAR_WORKSPACES:-1 2 3 4 5 6 7 8 9}"

color_for_app() {
  local app="${1,,}"
  case "$app" in
    ghostty)                            echo "0xff7fbbb3" ;;
    *firefox*)                          echo "0xffff7139" ;;
    *chrome*|chromium)                  echo "0xff4285f4" ;;
    safari)                             echo "0xff006cff" ;;
    arc)                                echo "0xfffc6dfe" ;;
    *intellij*)                         echo "0xfffc801d" ;;
    *"visual studio"*|code)             echo "0xff007acc" ;;
    zed*)                               echo "0xff8dd0e4" ;;
    neovim|nvim)                        echo "0xff57a143" ;;
    slack)                              echo "0xff611f69" ;;
    discord)                            echo "0xff5865f2" ;;
    obsidian)                           echo "0xff7c3aed" ;;
    spotify)                            echo "0xff1db954" ;;
    finder)                             echo "0xff4097e2" ;;
    mail)                               echo "0xff1a8cff" ;;
    messages)                           echo "0xff34c759" ;;
    calendar)                           echo "0xffff3b30" ;;
    preview)                            echo "0xff59a8eb" ;;
    *"activity monitor"*)               echo "0xff30d158" ;;
    *"system settings"*|*"system preferences"*) echo "0xff8e8e93" ;;
    1password*|*onepassword*)           echo "0xff0572ec" ;;
    raycast)                            echo "0xffff6363" ;;
    orbstack)                           echo "0xff3b82f6" ;;
    claude)                             echo "0xffcc9b7a" ;;
    codex)                              echo "0xff10a37f" ;;
    cursor)                             echo "0xff007acc" ;;
    *"screen sharing"*)                 echo "0xff4097e2" ;;
    zoom*)                              echo "0xff2d8cff" ;;
    *teams*)                            echo "0xff6264a7" ;;
    notion)                             echo "0xffe0e0e0" ;;
    wezterm)                            echo "0xff4e49ee" ;;
    alacritty)                          echo "0xfff0c674" ;;
    kitty)                              echo "0xff7ebae4" ;;
    iterm*|terminal)                    echo "0xff34c759" ;;
    *steam*)                            echo "0xff66c0f4" ;;
    balatro)                            echo "0xffee4035" ;;
    *)                                  echo "0xff859289" ;;
  esac
}

declare -A BADGE_CACHE

workspace_badges_enabled() {
  case "${SKETCHYBAR_WORKSPACE_BADGES:-1}" in
    0|false|False|FALSE|no|No|NO|off|Off|OFF) return 1 ;;
    *) return 0 ;;
  esac
}

prefetch_badges() {
  workspace_badges_enabled || return 0
  local apps=("$@")
  (( ${#apps[@]} == 0 )) && return
  local args=() app
  for app in "${apps[@]}"; do
    args+=(info -only StatusLabel "$app")
  done
  local lines=()
  mapfile -t lines < <(lsappinfo "${args[@]}" 2>/dev/null || true)
  (( ${#lines[@]} != ${#apps[@]} )) && {
    echo "aerospace.sh: badge prefetch line count mismatch (${#lines[@]} vs ${#apps[@]}), skipping badges" >&2
    return
  }
  local i label
  for i in "${!apps[@]}"; do
    label=""
    if [[ "${lines[$i]}" =~ \"label\"=\"([^\"]*)\" ]]; then
      label="${BASH_REMATCH[1]}"
    fi
    BADGE_CACHE[${apps[$i]}]="$label"
  done
}

workspace_app_has_badge() {
  workspace_badges_enabled || return 1
  has_app_badge_label "${BADGE_CACHE[$1]-}"
}

FOCUSED="${FOCUSED_WORKSPACE:-$(aerospace list-workspaces --focused 2>/dev/null || true)}"

declare -A APPS_BY_WS

while IFS='|' read -r ws app; do
  [[ -z "$ws" || -z "$app" ]] && continue
  existing="${APPS_BY_WS[$ws]:-}"
  if [[ $'\n'"$existing"$'\n' != *$'\n'"$app"$'\n'* ]]; then
    APPS_BY_WS[$ws]="${existing:+$existing$'\n'}$app"
  fi
done < <(aerospace list-windows --all --format '%{workspace}|%{app-name}' 2>/dev/null || true)

declare -A SEEN_APPS
ALL_APPS=()
for ws in "${!APPS_BY_WS[@]}"; do
  while IFS= read -r app; do
    [[ -z "$app" || -n "${SEEN_APPS[$app]+x}" ]] && continue
    SEEN_APPS[$app]=1
    ALL_APPS+=("$app")
  done <<<"${APPS_BY_WS[$ws]}"
done
prefetch_badges "${ALL_APPS[@]}"

SETS=()
for sid in "${WORKSPACES[@]}"; do
  if [[ "$sid" == "$FOCUSED" ]]; then
    SETS+=(--set "workspace.$sid" icon.highlight=on
           --set "workspace_bracket.$sid" "background.color=$BG2")
  else
    SETS+=(--set "workspace.$sid" icon.highlight=off
           --set "workspace_bracket.$sid" "background.color=$BG")
  fi

  apps_raw="${APPS_BY_WS[$sid]:-}"
  i=0
  if [[ -n "$apps_raw" ]]; then
    mapfile -t apps <<<"$apps_raw"
    for app in "${apps[@]}"; do
      (( i >= MAX_APPS )) && break
      __icon_map "$app"
      if [[ "$sid" == "$FOCUSED" ]]; then
        color="$(color_for_app "$app")"
      else
        color=$GRAY
      fi

      if workspace_app_has_badge "$app"; then
        SETS+=(--set "workspace.$sid.app.$i"
               "icon=$icon_result" "icon.color=$color"
               icon.padding_right=$SKETCHYBAR_WS_BADGE_ICON_PADDING_RIGHT
               "label=$SKETCHYBAR_WS_BADGE_DOT"
               "label.font=$SKETCHYBAR_WS_BADGE_LABEL_FONT"
               "label.color=$RED"
               "label.padding_left=$SKETCHYBAR_WS_BADGE_LABEL_PADDING_LEFT"
               "label.padding_right=$SKETCHYBAR_WS_BADGE_LABEL_PADDING_RIGHT"
               "label.y_offset=$SKETCHYBAR_WS_BADGE_LABEL_Y_OFFSET"
               "label.drawing=on"
               background.drawing=off
               drawing=on)
      else
        SETS+=(--set "workspace.$sid.app.$i"
               "icon=$icon_result" "icon.color=$color"
               icon.padding_right=0
               label="" label.drawing=off label.padding_left=0
               background.drawing=off
               drawing=on)
      fi
      # ((i++)) returns status 1 when i is 0, which set -e treats as a failure.
      i=$((i+1))
    done
  fi
  while (( i < MAX_APPS )); do
    SETS+=(--set "workspace.$sid.app.$i" drawing=off)
    i=$((i+1))
  done
done

sketchybar "${SETS[@]}"
