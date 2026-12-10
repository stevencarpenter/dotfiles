#!/usr/bin/env bash
# A split-pane teammate's finished turn fires no hook in the lead: TeammateIdle
# fires for in-process teammates only. The lead's Stop event is the nearest substitute.
set -uo pipefail

reap_timeout_secs="${AGENT_REAP_HOOK_TIMEOUT_SECS:-14}"
if ! [[ "${reap_timeout_secs}" =~ ^[0-9]+$ ]] || ((reap_timeout_secs > 14)); then
  reap_timeout_secs=14
fi
readonly REAP_TIMEOUT_SECS="${reap_timeout_secs}"
readonly REAP_TERM_GRACE_SECS=1

hook_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly HOOK_LIB="${hook_dir}/lib"

log="${HOME}/.claude/logs/agent-reap-stop.log"
mkdir -p "${log%/*}" 2>/dev/null || true

if [[ ! -d "${HOOK_LIB}" ]]; then
  printf '%s missing hook lib: %s (run `dfm sync`)\n' \
    "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "${HOOK_LIB}" >>"$log" 2>/dev/null || true
  exit 0
fi

agent_reap_bin="$(command -v agent-reap 2>/dev/null)" || exit 0

payload=""
if read -r -t 1 -d '' payload <&0 2>/dev/null || [[ -n "$payload" ]]; then
  :
fi
[[ -n "$payload" ]] || exit 0

session_id="$(
  printf '%s' "$payload" \
    | /usr/bin/python3 "${HOOK_LIB}/parse-session-end-payload.py" 2>/dev/null
)" || exit 0
[[ -n "$session_id" ]] || exit 0
[[ "$session_id" =~ ^[[:alnum:]]+$ ]] || exit 0

[[ -d "${HOME}/.claude/teams/session-${session_id}" ]] || exit 0

{
  printf '\n=== %s session-%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$session_id"
  /usr/bin/python3 "${HOOK_LIB}/run-reap-worker.py" \
    --label "agent-reap Stop hook" \
    --timeout "$REAP_TIMEOUT_SECS" \
    --grace "$REAP_TERM_GRACE_SECS" \
    -- "$agent_reap_bin" reap --live-team "$session_id" --kill
} >>"$log" 2>&1 &
disown

exit 0
