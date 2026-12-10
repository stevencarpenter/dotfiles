#!/usr/bin/env bash
set -uo pipefail

reap_timeout_secs="${AGENT_REAP_HOOK_TIMEOUT_SECS:-14}"
if ! [[ "${reap_timeout_secs}" =~ ^[0-9]+$ ]] || ((reap_timeout_secs > 14)); then
  reap_timeout_secs=14
fi
readonly REAP_TIMEOUT_SECS="${reap_timeout_secs}"
readonly REAP_TERM_GRACE_SECS=1

hook_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly HOOK_LIB="${hook_dir}/lib"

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

team_dir="${HOME}/.claude/teams/session-${session_id}"

log="${HOME}/.claude/logs/agent-reap-session-end.log"
mkdir -p "${log%/*}" 2>/dev/null || true

worker_status=1
{
  printf '\n=== %s session-%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$session_id"
  /usr/bin/python3 "${HOOK_LIB}/run-reap-worker.py" \
    --label "agent-reap hook" \
    --timeout "$REAP_TIMEOUT_SECS" \
    --grace "$REAP_TERM_GRACE_SECS" \
    -- "$agent_reap_bin" reap --team "$session_id" --kill
  worker_status=$?
} >>"$log" 2>&1 || true

if (( worker_status == 0 )); then
  if ! rm -rf -- "${team_dir}" 2>>"$log"; then
    printf 'warning: could not remove %s\n' "${team_dir}" >>"$log" 2>/dev/null || true
  fi
fi

exit 0
