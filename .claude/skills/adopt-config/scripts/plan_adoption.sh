#!/usr/bin/env bash
set -euo pipefail

DOTFILES="${DOTFILES:-$HOME/.dotfiles}"

die() { printf 'plan_adoption: %s\n' "$1" >&2; exit 2; }

[ $# -eq 1 ] || die "expected exactly one argument (a path under \$HOME)"
raw="$1"

case "$raw" in
  /*) abs="$raw" ;;
  "~/"*) abs="$HOME/${raw#"~/"}" ;;
  *) abs="$PWD/$raw" ;;
esac
abs="${abs%/}"

case "$abs" in
  "$HOME"/*) : ;;
  *) die "path must live under \$HOME ($HOME); got: $abs" ;;
esac

rel="${abs#"$HOME"/}"

echo "== Adoption plan for: $abs =="
echo

if [ -L "$abs" ]; then
  link_dest="$(readlink "$abs")"
  resolved="$(cd "$(dirname "$abs")" 2>/dev/null && realpath "$abs" 2>/dev/null || true)"
  case "$resolved" in
    "$DOTFILES"/*)
      echo "ALREADY ADOPTED: $abs is a symlink resolving into the repo:"
      echo "  -> $resolved"
      echo "Edit that repo file directly; it's live. If the manager does not own the link yet"
      echo "(made by stow or by hand), the plan shows it as 'adopt'. dfm sync withholds it and"
      echo "prints the --allow-adopt flag to add."
      exit 0
      ;;
    *)
      echo "NOTE: $abs is already a symlink (-> $link_dest) but NOT into the repo."
      echo "      Investigate before adopting; this script assumes a real file/dir."
      echo
      ;;
  esac
fi

[ -e "$abs" ] || die "no such file or directory: $abs"

state_glob_regex='\.(log|db|sqlite3?|lock|sock|pid|tmp)$|(^|/)(cache|caches|state|logs|history|sessions|repos|tmp)(/|$)|(^|/)\.git(/|$)'

if [ -f "$abs" ]; then
  echo "SOURCE TYPE : single file"
  echo "RECOMMEND   : file-level link (link the file itself)"
  link_rel="$rel"
else
  echo "SOURCE TYPE : directory"
  state_hits="$(find "$abs" -mindepth 1 -maxdepth 2 2>/dev/null \
    | sed "s#^$abs/##" \
    | rg -i "$state_glob_regex" || true)"
  if [ -n "$state_hits" ]; then
    echo "RECOMMEND   : FILE-level link (tool writes state in this dir):"
    printf '%s\n' "$state_hits" | sed 's/^/                - /' | head -8
    echo "              Link only the config file(s) below, NOT the directory."
    cfg="$(find "$abs" -maxdepth 1 -type f \
             \( -name 'config*' -o -name '*.toml' -o -name '*.json' \
                -o -name '*.yaml' -o -name '*.yml' -o -name '*.conf' -o -name '*.ini' \) \
             2>/dev/null | sed "s#^$abs/##" | head -1 || true)"
    if [ -n "$cfg" ]; then
      link_rel="$rel/$cfg"
      echo "              Likely config file: $cfg"
    else
      link_rel="$rel/<config-file>"
      echo "              (couldn't auto-detect the config file: fill in <config-file>)"
    fi
  else
    echo "RECOMMEND   : consider a directory link; no known state markers detected."
    echo "              (Re-check after real use; tools may write state later.)"
    link_rel="$rel"
  fi
fi
echo

live="$HOME/$link_rel"
repo_target="$DOTFILES/home/$link_rel"
echo "REPO TARGET : home/$link_rel"
if [ -e "$repo_target" ] || [ -L "$repo_target" ]; then
  echo "             (already present in repo: you may be re-adopting)"
fi
echo "COLLISION   : a real '$live' makes the plan block with E_CONFLICT; no flag overrides it."
echo "             -> verify the repo copy, then move the original aside before planning:"
echo "                mv '$live' '$live.pre-dfm'"
echo "                (for a link, --allow-adopt applies only when the live path already is the exact symlink)."
echo

link_id="$(printf '%s' "${link_rel#.}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//')"
echo "ADD TO the right dfm-module-*.toml:"
echo
echo "[[resources]]"
echo "id = \"$link_id\""
echo "kind = \"link\""
echo "adapter = \"fs-link/v1\""
echo "target = \"$link_rel\""
echo "[resources.value]"
echo "source = \"home/$link_rel\""
if [ -d "$abs" ] && [ "$link_rel" = "$rel" ]; then
  echo "directory = true"
fi
echo

cat <<'EOF'
DECIDE (not auto-detectable):
  [ ] Existing package owner; if adopting it, Brewfile (formula, cask, font) OR
      home/.config/mise/ (version-managed CLI).
  [ ] Which module: dfm-module-core.toml (all) / dfm-module-personal.toml / dfm-module-<cap>.toml.

THEN:
  1) cp the config into home/<path>   2) add the stanza above
  3) verify the copy, then move the original aside (the mv under COLLISION); keep
     that backup until step 5 passes
  4) dfm sync --preview, then dfm sync when a sync is authorized
  5) realpath the deployed path -> must land in ~/.dotfiles; the tool reads it; delete the backup

Full runbook: docs/adopting-a-config.md
EOF
