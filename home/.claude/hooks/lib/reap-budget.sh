# shellcheck shell=bash
readonly REAP_PAYLOAD_READ_SECS=1
readonly REAP_TERM_GRACE_SECS=1
readonly REAP_MAX_TIMEOUT_SECS=14

reap_timeout_secs="${AGENT_REAP_HOOK_TIMEOUT_SECS:-${REAP_MAX_TIMEOUT_SECS}}"
if ! [[ "${reap_timeout_secs}" =~ ^[0-9]+$ ]] || ((reap_timeout_secs > REAP_MAX_TIMEOUT_SECS)); then
  reap_timeout_secs="${REAP_MAX_TIMEOUT_SECS}"
fi
readonly REAP_TIMEOUT_SECS="${reap_timeout_secs}"
