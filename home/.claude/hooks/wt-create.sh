#!/usr/bin/env bash
# Writes the wt-created worktree path to stdout (Claude Code uses this).
# Any non-zero exit aborts worktree creation in Claude Code.
set -euo pipefail

command -v wt >/dev/null 2>&1 || { echo "wt-create.sh: wt not on PATH; hook cannot create worktree" >&2; exit 1; }
command -v jq >/dev/null 2>&1 || { echo "wt-create.sh: jq not on PATH; hook cannot parse payload" >&2; exit 1; }

payload="$(cat)"

proposed=$(printf '%s' "$payload" | jq -r '.worktree_path // ""' 2>/dev/null || true)

suffix=""
if [ -n "$proposed" ]; then
  candidate="$(basename -- "$proposed")"
  candidate="${candidate#worktree-}"
  if [ -n "$candidate" ] \
      && git check-ref-format --allow-onelevel "claude/$candidate" >/dev/null 2>&1; then
    suffix="$candidate"
  fi
fi

[ -z "$suffix" ] && suffix="$(date +%y%m%d-%H%M%S)-$$-$(printf '%04x' "$RANDOM")"

branch="claude/${suffix}"

result="$(wt switch --create --no-cd --yes --format=json "$branch")"
printf '%s' "$result" | jq -r '.path'
