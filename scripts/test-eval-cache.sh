#!/usr/bin/env bash
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lib="${repo_root}/home/.config/zsh/lib/eval-cache.zsh"

if ! command -v zsh >/dev/null 2>&1; then
  echo "FAIL: zsh is required to test eval-cache.zsh but is not installed" >&2
  exit 1
fi
if [[ ! -r "${lib}" ]]; then
  echo "FAIL: ${lib} not found (moved? update this test)" >&2
  exit 1
fi

failures=0
fail() {
  echo "FAIL: $1" >&2
  failures=$((failures + 1))
}

work="$(mktemp -d "${TMPDIR:-/tmp}/eval-cache-test.XXXXXX")"
trap 'rm -rf "${work}"' EXIT

zc() {
  local script="$1"
  perl -e 'alarm 20; exec @ARGV' -- \
    zsh -f -c "XDG_CACHE_HOME=${work}/cache; source ${lib}; ${script}"
}

new_tool() {
  {
    printf '#!/bin/sh\n'
    printf 'echo TOOL_RAN >> %s/runs.log\n' "${work}"
    # shellcheck disable=SC2016
    printf 'echo "export ZC_MARKER=$(cat %s)"\n' "$2"
  } >"$1"
  chmod +x "$1"
}

runs() { [[ -f "${work}/runs.log" ]] && wc -l <"${work}/runs.log" | tr -d ' ' || echo 0; }
reset_runs() { : >"${work}/runs.log"; }

tool="${work}/faketool"
conf="${work}/faketool.conf"

echo "config-v1" >"${conf}"
new_tool "${tool}" "${conf}"
reset_runs
out="$(zc "zcached -k ${conf} ft ${tool} ${tool}; echo MARKER=\$ZC_MARKER")"
[[ "${out}" == *"MARKER=config-v1"* ]] || fail "cold cache did not source the tool's output (got: ${out})"
[[ -f "${work}/cache/zsh-eval-cache/ft.zsh" ]] || fail "cold cache did not write a cache file"
[[ "$(runs)" == 1 ]] || fail "cold cache ran the tool $(runs) times, expected 1"

reset_runs
out="$(zc "zcached -k ${conf} ft ${tool} ${tool}; echo MARKER=\$ZC_MARKER")"
[[ "${out}" == *"MARKER=config-v1"* ]] || fail "warm cache did not source the cached script"
[[ "$(runs)" == 0 ]] || fail "warm cache re-ran the tool $(runs) times, expected 0"

echo "config-v2" >"${conf}"
touch -t 203001010101 "${conf}"
reset_runs
out="$(zc "zcached -k ${conf} ft ${tool} ${tool}; echo MARKER=\$ZC_MARKER")"
[[ "$(runs)" == 1 ]] || fail "a changed -k input did not invalidate the cache (tool ran $(runs) times)"
[[ "${out}" == *"MARKER=config-v2"* ]] || fail "stale cached output was served after the -k input changed (got: ${out})"

new_tool "${tool}" "${conf}"
printf '# rebuilt\n' >>"${tool}"
touch -t 203001010102 "${tool}"
reset_runs
zc "zcached -k ${conf} ft ${tool} ${tool}" >/dev/null
[[ "$(runs)" == 1 ]] || fail "a changed binary did not invalidate the cache (tool ran $(runs) times)"

solo="${work}/solotool"
new_tool "${solo}" "${conf}"
zc "zcached st ${solo} ${solo}" >/dev/null
stamp="$(head -1 "${work}/cache/zsh-eval-cache/st.zsh")"
if [[ ! "${stamp}" =~ ^\#\ [0-9]+:[0-9]+$ ]]; then
  fail "single-input stamp is not the original '# <mtime>:<size>' format: ${stamp}"
fi

two_field="$(head -1 "${work}/cache/zsh-eval-cache/ft.zsh")"
if [[ ! "${two_field}" =~ ^\#\ [0-9]+:[0-9]+\ [0-9]+:[0-9]+$ ]]; then
  fail "-k caller stamp does not carry two inputs: ${two_field}"
fi

zc "zcached -k; exit \$?" >/dev/null 2>&1
rc=$?
[[ ${rc} -eq 2 ]] || fail "a valueless trailing -k returned ${rc}, expected 2 (a 20s timeout here means it hung)"

zc "zcached; exit \$?" >/dev/null 2>&1
rc=$?
[[ ${rc} -ne 0 ]] || fail "a zero-argument zcached returned success"

zc "setopt nounset; zcached; exit \$?" >/dev/null 2>&1
rc=$?
[[ ${rc} -ne 0 ]] || fail "a zero-argument zcached under 'setopt nounset' returned success"

new_tool "${tool}" "${conf}"
reset_runs
zc "zcached -k ${work}/does-not-exist ghost ${tool} ${tool}" >/dev/null
[[ -f "${work}/cache/zsh-eval-cache/ghost.zsh" ]] ||
  fail "a missing -k path suppressed caching entirely"
ghost_stamp="$(head -1 "${work}/cache/zsh-eval-cache/ghost.zsh")"
[[ "${ghost_stamp}" == *" 0:0" ]] ||
  fail "a missing -k path did not stamp as 0:0 (got: ${ghost_stamp})"

zc "zcached absent ${work}/nope ${work}/nope; exit \$?" >/dev/null 2>&1
rc=$?
[[ ${rc} -eq 0 ]] || fail "zcached with a non-executable binary returned ${rc}, expected 0"

if ((failures > 0)); then
  echo "${failures} check(s) failed" >&2
  exit 1
fi

echo "eval-cache OK (cache hit/miss, -k invalidation, stamp formats, arity guards, absent inputs)"
