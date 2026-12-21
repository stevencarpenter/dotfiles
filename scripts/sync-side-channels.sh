#!/usr/bin/env bash
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
npx_bin="${NPX_BIN:-npx}"
mise_bin="${MISE_BIN:-mise}"
capability_bin="${HOST_CAPABILITY_BIN:-$repo_root/scripts/host-capability.sh}"
hooks_sync_bin="${HOOKS_SYNC_BIN:-$repo_root/scripts/hooks-sync.sh}"
jq_bin="${JQ_BIN:-jq}"
pi_dir="${PI_AGENT_DIR:-$HOME/.pi/agent}"
state_home="${XDG_STATE_HOME:-$HOME/.local/state}"
log_dir="$state_home/dotfiles"
log="$log_dir/side-channels.log"

hooks_sync() {
  echo "==> hooks-sync: MCP client configs, then the skills fan-out"
  "$hooks_sync_bin"
}

gh_axi_skill() {
  [ "$("$capability_bin" skills)" = "1" ] || return 0
  if ! command -v "$mise_bin" >/dev/null 2>&1; then
    echo "error: mise not found; cannot run npx to refresh the gh-axi skill" >&2
    return 1
  fi
  echo "==> Refreshing upstream gh-axi skill"
  # dfm clears the environment of its updaters. Without XDG_STATE_HOME, the skills CLI writes
  # ~/.agents/.skill-lock.json instead of the record that an interactive shell uses.
  DISABLE_TELEMETRY=1 XDG_STATE_HOME="$state_home" "$mise_bin" exec -- "$npx_bin" --yes skills@latest add \
    https://github.com/kunchenguid/gh-axi/tree/main/skills/gh-axi \
    --skill gh-axi --global --yes --agent claude-code codex
}

pi_models() {
  local identity shared="$repo_root/home/.pi/agent/models.json" target="$pi_dir/models.json"
  local overlay tmp
  identity="$("$capability_bin" --identity)" || return 1
  overlay="$pi_dir/models.$identity.json"
  mkdir -p "$pi_dir" && tmp="$(mktemp "$pi_dir/.models.json.XXXXXX")" || return 1
  if [ -f "$overlay" ]; then
    if ! command -v "$jq_bin" >/dev/null 2>&1; then
      echo "error: jq not found; cannot merge $overlay into $target" >&2
      rm -f "$tmp"
      return 1
    fi
    echo "==> Writing $target (shared + models.$identity.json)"
    "$jq_bin" -s '.[0] * .[1]' "$shared" "$overlay" >"$tmp" || { rm -f "$tmp"; return 1; }
  else
    echo "==> Writing $target (shared; no models.$identity.json)"
    cp "$shared" "$tmp" || { rm -f "$tmp"; return 1; }
  fi
  chmod 644 "$tmp" && mv -f "$tmp" "$target"
}

# Pi appends ~/.pi/agent/APPEND_SYSTEM.md to its system prompt. Write the body of
# the Claude Code STE output style there, so one file sets the output style for
# Claude Code, Codex (mcp_sync sets developer_instructions) and Pi.
pi_output_style() {
  local style="$HOME/.claude/output-styles/STE.md" target="$pi_dir/APPEND_SYSTEM.md" tmp
  if [ ! -f "$style" ]; then
    echo "==> Skipping $target (no $style)"
    return 0
  fi
  mkdir -p "$pi_dir" && tmp="$(mktemp "$pi_dir/.APPEND_SYSTEM.md.XXXXXX")" || return 1
  LC_ALL=C awk -f "$repo_root/scripts/output-style-body.awk" "$style" >"$tmp" ||
    { rm -f "$tmp"; return 1; }
  if [ ! -s "$tmp" ]; then
    echo "error: $style has no body" >&2
    rm -f "$tmp"
    return 1
  fi
  echo "==> Writing $target (body of $style)"
  chmod 644 "$tmp" && mv -f "$tmp" "$target"
}

timed() {
  local name="$1" start=$SECONDS rc=0
  shift
  "$@" || rc=$?
  echo "--- $name: $((SECONDS - start)) s (exit $rc)"
  return "$rc"
}

main() {
  echo "side-channels: started $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  failed=""
  timed hooks-sync hooks_sync || failed="$failed hooks-sync"
  timed gh-axi gh_axi_skill || failed="$failed gh-axi"
  timed pi-models pi_models || failed="$failed pi-models"
  timed pi-output-style pi_output_style || failed="$failed pi-output-style"
  if [ -n "$failed" ]; then
    echo "side-channels: failed steps:$failed; full output in $log" >&2
    return 1
  fi
  echo "side-channels: all steps passed; full output in $log"
}

mkdir -p "$log_dir" && (umask 077 && : >"$log") && chmod 600 "$log" ||
  { echo "error: cannot write the log $log" >&2; exit 1; }
main 2>&1 | tee "$log"
status=("${PIPESTATUS[@]}")
[ "${status[0]}" -eq 0 ] || exit "${status[0]}"
[ "${status[1]}" -eq 0 ] ||
  { echo "error: the log $log is incomplete (tee exited ${status[1]})" >&2; exit 1; }
