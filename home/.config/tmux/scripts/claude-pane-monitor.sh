#!/usr/bin/env bash
set -euo pipefail

tmux set-option -gq status-style "bg=#2f383e"
tmux set-option -gq status-bg "#2f383e"
tmux set-option -gq window-status-style "bg=#2f383e"
tmux set-option -gq window-status-current-style "bg=#2f383e"

# Override active tab format: underline + brighter text (dotbar has no underline option)
tmux set-option -gq window-status-current-format \
  '#[fg=#d3c6aa,bg=#2f383e,underscore,us=#83c092]#{?#{==:#{@claude_state},working},#[fg=#a7c080],#{?#{==:#{@claude_state},idle},#[fg=#dbbc7f],}} #W #[nounderscore]'

for win_id in $(tmux list-windows -F '#{window_id}' 2>/dev/null); do
    title=$(tmux display-message -t "$win_id" -p '#{pane_title}' 2>/dev/null) || continue

    if [[ "$title" == ✳* ]]; then
        tmux set-option -wq -t "$win_id" @claude_state "idle"
    elif [[ "$title" =~ ^[⠀-⣿][[:space:]] ]]; then
        tmux set-option -wq -t "$win_id" @claude_state "working"
    else
        tmux set-option -wq -t "$win_id" @claude_state ""
    fi
done

readonly WARN_AT="${CLAUDE_TEAMMATE_WARN:-4}"
readonly ALARM_AT="${CLAUDE_TEAMMATE_ALARM:-8}"

# Exclude tmux itself: its server argv can contain the teammate launch command.
census=$(ps -eo rss=,command= 2>/dev/null |
    awk '/--agent-id [^ ]+@session-/ && $2 !~ /(^|\/)tmux$/ { n++; kb += $1 }
         END { print n+0, kb+0 }') || census="0 0"
count=${census% *}
rss_kb=${census#* }

tmux set-option -gq @claude_teammates "$count"
tmux set-option -gq @claude_teammate_rss_kb "$rss_kb"

if (( count >= WARN_AT )); then
    if (( count >= ALARM_AT )); then
        colour="#e67e80"
    else
        colour="#dbbc7f"
    fi
    if (( rss_kb >= 1048576 )); then
        size=$(awk -v k="$rss_kb" 'BEGIN{ printf "%.1fG", k/1048576 }')
    else
        size=$(awk -v k="$rss_kb" 'BEGIN{ printf "%dM", k/1024 }')
    fi
    printf '#[fg=%s]⚑%d agents %s#[default] ' "$colour" "$count" "$size"
fi
