#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT

if [ ! -x "$repo_root/scripts/sync-side-channels.sh" ]; then
  echo "missing executable scripts/sync-side-channels.sh" >&2
  exit 1
fi

mkdir -p "$fixture/bin" "$fixture/home"

cat >"$fixture/bin/git" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf 'git %s\n' "$*" >>"$TEST_COMMAND_LOG"
if [ "${1:-}" = "clone" ]; then
  target="${@: -1}"
  mkdir -p "$target/.git"
  if [[ "$target" == */agent-registry ]]; then
    touch "$target/pyproject.toml"
  fi
fi
EOF

cat >"$fixture/bin/uv" <<'EOF'
#!/usr/bin/env bash
printf 'uv %s\n' "$*" >>"$TEST_COMMAND_LOG"
exit "${TEST_UV_STATUS:-0}"
EOF

cat >"$fixture/bin/mise" <<'EOF'
#!/usr/bin/env bash
printf 'mise %s\n' "$*" >>"$TEST_COMMAND_LOG"
if [ "${1:-}" = exec ]; then
  shift
  while [ "$#" -gt 0 ] && [ "$1" != -- ]; do shift; done
  shift
  exec "$@"
fi
EOF

cat >"$fixture/bin/hooks-sync" <<'EOF'
#!/usr/bin/env bash
printf 'hooks-sync\n' >>"$TEST_COMMAND_LOG"
exit "${TEST_HOOKS_STATUS:-0}"
EOF

cat >"$fixture/bin/npx" <<'EOF'
#!/usr/bin/env bash
printf 'npx %s\n' "$*" >>"$TEST_COMMAND_LOG"
printf '%s\n' "${XDG_STATE_HOME:-unset}" >>"$TEST_COMMAND_LOG.xdg"
exit "${TEST_SKILLS_STATUS:-0}"
EOF

cat >"$fixture/bin/codex" <<'EOF'
#!/usr/bin/env bash
printf 'codex %s\n' "$*" >>"$TEST_COMMAND_LOG"
EOF

cat >"$fixture/bin/host-capability" <<'EOF'
#!/usr/bin/env bash
case "${1:-}" in
  --identity) printf '%s' "${MOCK_IDENTITY:?}" ;;
  agents) printf '%s' "${MOCK_AGENTS:?}" ;;
  mcp) printf '%s' "${MOCK_MCP:-1}" ;;
  skills) printf '%s' "${MOCK_SKILLS:-1}" ;;
  *) exit 2 ;;
esac
EOF

cat >"$fixture/bin/op-render" <<'EOF'
#!/usr/bin/env bash
printf 'op-render session=%s\n' "${OP_SESSION_test:-none}" >>"$TEST_COMMAND_LOG"
EOF

cat >"$fixture/bin/op" <<'EOF'
#!/usr/bin/env bash
printf 'op %s\n' "$*" >>"$TEST_COMMAND_LOG"
[ "${1:-}" = "signin" ] && printf 'export OP_SESSION_test="tok"\n'
exit 0
EOF

chmod +x "$fixture/bin/git" "$fixture/bin/uv" "$fixture/bin/mise" "$fixture/bin/host-capability" \
  "$fixture/bin/op-render" "$fixture/bin/op" "$fixture/bin/npx" "$fixture/bin/hooks-sync" "$fixture/bin/codex"

run_sync() {
  local identity="$1"
  local agents="$2"
  local run_name="${3:-$identity}"
  local run_root="$fixture/$run_name"
  mkdir -p "$run_root/home/.pi/agent" "$run_root/home/.claude/output-styles"
  if [ "${TEST_NO_STYLE:-0}" = 1 ]; then
    rm -f "$run_root/home/.claude/output-styles/STE.md"
  else
    ln -sf "$repo_root/home/.claude/output-styles/STE.md" "$run_root/home/.claude/output-styles/STE.md"
  fi
  printf '%s\n' '{"providers": {"fixture": {"apiKey": "fixture"}}}' >"$run_root/home/.pi/agent/models.personal.json"
  : >"$run_root/commands.log"
  TEST_COMMAND_LOG="$run_root/commands.log" \
    MOCK_IDENTITY="$identity" \
    MOCK_AGENTS="$agents" \
    HOST_CAPABILITY_BIN="$fixture/bin/host-capability" \
    HOME="$run_root/home" \
    CODEX_HOME="$run_root/home/.codex" \
    XDG_STATE_HOME="${TEST_XDG_STATE_HOME-$run_root/state}" \
    HOOKS_SYNC_BIN="$fixture/bin/hooks-sync" \
    PATH="${PATH_PREFIX:+$PATH_PREFIX:}$fixture/bin:/usr/bin:/bin" \
    GIT_BIN="$fixture/bin/git" \
    UV_BIN="$fixture/bin/uv" \
    MISE_BIN="${TEST_MISE_BIN:-$fixture/bin/mise}" \
    NPX_BIN="${TEST_NPX_BIN:-$fixture/bin/npx}" \
    OP_RENDER_BIN="$fixture/bin/op-render" \
    OP_BIN="$fixture/bin/op" \
    "$repo_root/scripts/sync-side-channels.sh" >"$run_root/output"
}

run_sync work 0
if ! rg -Fxq 'npx --yes skills@latest add https://github.com/kunchenguid/gh-axi/tree/main/skills/gh-axi --skill gh-axi --global --yes --agent claude-code codex' "$fixture/work/commands.log"; then
  echo "sync did not refresh the declared upstream skill noninteractively" >&2
  exit 1
fi
if ! rg -q '^mise exec -- \S*npx --yes skills@latest add ' "$fixture/work/commands.log"; then
  echo "sync did not run npx through mise exec" >&2
  exit 1
fi
if rg -q '^mise (install|upgrade)' "$fixture/work/commands.log"; then
  echo "sync ran a mise install or upgrade that dfm's gated mise updater owns" >&2
  exit 1
fi
if rg -q '^git clone .* /[^ ]*/agent-registry$' "$fixture/work/commands.log"; then
  echo "work sync contacted the personal agent registry" >&2
  exit 1
fi

run_sync personal 1
if ! rg -Fxq 'npx --yes skills@latest add https://github.com/kunchenguid/gh-axi/tree/main/skills/gh-axi --skill gh-axi --global --yes --agent claude-code codex' "$fixture/personal/commands.log"; then
  echo "personal sync did not refresh the declared upstream skill" >&2
  exit 1
fi
if rg -q '^git ' "$fixture/personal/commands.log"; then
  echo "personal sync ran git, but no side channel clones a repo" >&2
  exit 1
fi
pi_target="$fixture/personal/home/.pi/agent/models.json"
if [ -L "$pi_target" ] || ! jq -e '.providers.fixture.apiKey == "fixture"' "$pi_target" >/dev/null; then
  echo "personal sync did not merge models.personal.json into pi models.json" >&2; exit 1
fi
shared_before="$(cat "$repo_root/home/.pi/agent/models.json")"
ln -sf "$repo_root/home/.pi/agent/models.json" "$pi_target"
run_sync personal 1 personal
if [ -L "$pi_target" ] || [ "$(cat "$repo_root/home/.pi/agent/models.json")" != "$shared_before" ]; then
  echo "pi models merge wrote through a link into the checkout" >&2; exit 1
fi
if ! cmp -s "$fixture/work/home/.pi/agent/models.json" "$repo_root/home/.pi/agent/models.json"; then
  echo "work sync did not write the shared pi models.json unchanged" >&2; exit 1
fi

for run in personal work; do
  append="$fixture/$run/home/.pi/agent/APPEND_SYSTEM.md"
  if [ -L "$append" ] || ! rg -q 'Simplified Technical English' "$append" ||
    rg -q -e '^---$' -e 'keep-coding-instructions' "$append" || [ -z "$(head -n 1 "$append")" ]; then
    echo "$run sync did not write the STE output-style body to pi APPEND_SYSTEM.md" >&2; exit 1
  fi
done
TEST_NO_STYLE=1 run_sync work 0 nostyle
if [ -e "$fixture/nostyle/home/.pi/agent/APPEND_SYSTEM.md" ] ||
  ! rg -q 'Skipping .*APPEND_SYSTEM.md' "$fixture/nostyle/output"; then
  echo "sync without an STE output style wrote pi APPEND_SYSTEM.md" >&2; exit 1
fi

for run in personal work; do
  if rg -iq '^codex plugin .*ponytail' "$fixture/$run/commands.log"; then
    echo "$run sync tried to install Ponytail in Codex" >&2
    exit 1
  fi
  if rg -q 'op-render|op signin' "$fixture/$run/commands.log"; then
    echo "$run sync ran op-render or op signin, which dfm's secrets scope replaced" >&2
    exit 1
  fi
  if rg -q 'agent-registry|tmux-plugins/tpm|/plugins/tpm' "$fixture/$run/commands.log"; then
    echo "$run sync touched tpm or the agent registry, which dfm's checkouts own" >&2
    exit 1
  fi
done

if rg -q 'tool install' "$fixture/personal/commands.log"; then
  echo "sync installed a uv tool that dfm's uv-tool/v1 resources own" >&2
  exit 1
fi

for run in personal work; do
  if rg -q 'duckdb|lefthook' "$fixture/$run/commands.log"; then
    echo "$run sync ran a DuckDB or lefthook step that dfm owns" >&2
    exit 1
  fi
done

if [ "$(cat "$fixture/work/commands.log.xdg")" != "$fixture/work/state" ]; then
  echo 'the skills installer did not get XDG_STATE_HOME' >&2; exit 1
fi
TEST_XDG_STATE_HOME= run_sync work 0 without-xdg
if [ "$(cat "$fixture/without-xdg/commands.log.xdg")" != "$fixture/without-xdg/home/.local/state" ]; then
  echo 'without XDG_STATE_HOME, the skills installer would write ~/.agents/.skill-lock.json' >&2; exit 1
fi

MOCK_SKILLS=0 run_sync work 0 without-skills
if rg -q '^npx ' "$fixture/without-skills/commands.log"; then
  echo 'sync refreshed upstream skills with the skills capability disabled' >&2; exit 1
fi
if TEST_SKILLS_STATUS=1 run_sync work 0 skills-failed; then
  echo 'sync hid an upstream skill installation failure' >&2; exit 1
fi

if TEST_MISE_BIN="$fixture/bin/mise-missing" run_sync work 0 without-mise; then
  echo 'sync hid a missing mise dependency' >&2; exit 1
fi
if ! rg -Fq 'mise not found; cannot run npx to refresh the gh-axi skill' "$fixture/without-mise/output"; then
  echo 'sync did not explain the missing mise dependency' >&2; exit 1
fi
if ! rg -Fq 'side-channels: failed steps: gh-axi;' "$fixture/without-mise/output"; then
  echo 'the summary did not name the failed gh-axi step' >&2; exit 1
fi

if [ "$(head -n 1 "$fixture/personal/commands.log")" != hooks-sync ]; then
  echo 'sync did not run hooks-sync first' >&2; cat "$fixture/personal/commands.log" >&2; exit 1
fi

if TEST_HOOKS_STATUS=1 run_sync work 0 hooks-failed; then
  echo 'sync hid a failed hooks-sync step' >&2; exit 1
fi
if ! rg -q '^npx --yes skills@latest add ' "$fixture/hooks-failed/commands.log"; then
  echo 'a failed hooks-sync step stopped the gh-axi step' >&2; exit 1
fi
if ! rg -Fq 'side-channels: failed steps: hooks-sync;' "$fixture/hooks-failed/output"; then
  echo 'the summary did not name the failed hooks-sync step' >&2; exit 1
fi
if ! rg -Fq 'side-channels: failed steps: hooks-sync;' "$fixture/hooks-failed/state/dotfiles/side-channels.log"; then
  echo 'the side-channels log lacks the failure summary' >&2; exit 1
fi

log="$fixture/personal/state/dotfiles/side-channels.log"
run_sync personal 1
if [ -z "$(find "$log" -perm 0600 2>/dev/null)" ]; then
  echo "the side-channels log is missing or not mode 0600: $log" >&2; exit 1
fi
if ! cmp -s "$log" "$fixture/personal/output"; then
  echo 'the side-channels log does not hold the full output' >&2; exit 1
fi
if [ "$(rg -c '^==> Refreshing upstream gh-axi skill$' "$log")" != 1 ] ||
  [ "$(rg -c '^side-channels: all steps passed; full output in ' "$log")" != 1 ]; then
  echo 'the side-channels log was not truncated per run or lacks the step output' >&2; exit 1
fi

mkdir -p "$fixture/tee-bin"
printf '%s\n' '#!/usr/bin/env bash' 'cat >/dev/null' 'exit 1' >"$fixture/tee-bin/tee"
chmod +x "$fixture/tee-bin/tee"
cp -R "$fixture/bin/." "$fixture/tee-bin/"
if (PATH_PREFIX="$fixture/tee-bin" run_sync work 0 tee-failed) 2>"$fixture/tee-failed.stderr"; then
  echo 'sync hid a failing log writer' >&2; exit 1
fi
if ! rg -Fq 'is incomplete (tee exited 1)' "$fixture/tee-failed.stderr"; then
  echo 'sync did not explain the failing log writer' >&2; exit 1
fi

echo "side-channel sync honors the capability boundaries, runs every step and logs its output"
