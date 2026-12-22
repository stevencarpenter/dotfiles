#!/usr/bin/env bash
#   brew-sync.sh           brew bundle --no-upgrade: install missing items, upgrade nothing, link _brew completion
#   brew-sync.sh --check   report missing items; install nothing; exit non-zero on a gap
#   Applies Brewfile, Brewfile.<identity>, and Brewfile.<capability> for each selected capability below.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
brewfile="$repo/Brewfile"

export HOMEBREW_NO_ANALYTICS=1
export HOMEBREW_NO_ENV_HINTS=1
export HOMEBREW_BUNDLE_FILE="$brewfile"

mode=apply
case "${1:-}" in
  "") ;;
  --check) mode=check ;;
  *) echo "usage: ${0##*/} [--check]" >&2; exit 2 ;;
esac

command -v brew >/dev/null 2>&1 || { echo "error: brew not found" >&2; exit 1; }

brewfiles=("$brewfile")
identity="$("$repo/scripts/host-capability.sh" --identity || true)"
if [ -z "$identity" ]; then
  echo "note: no host identity; applying the shared Brewfile only" >&2
elif [ -f "$repo/Brewfile.$identity" ]; then
  brewfiles+=("$repo/Brewfile.$identity")
fi
for capability in tiling; do
  if [ "$("$repo/scripts/host-capability.sh" "$capability" 2>/dev/null || true)" = 1 ]; then
    brewfiles+=("$repo/Brewfile.$capability")
  fi
done

if [ "$mode" = check ]; then
  gap=0
  for file in "${brewfiles[@]}"; do
    brew bundle check --file "$file" --verbose || gap=1
  done
  exit "$gap"
fi

for file in "${brewfiles[@]}"; do
  brew bundle --file "$file" --no-upgrade
done

src="$(brew --prefix)/completions/zsh/_brew"
dir="$(brew --prefix)/share/zsh/site-functions"
if [ -e "$src" ] && [ -d "$dir" ]; then
  ln -sfn "$src" "$dir/_brew"
fi
