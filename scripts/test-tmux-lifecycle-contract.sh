#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
test_root="$(mktemp -d /tmp/dotfiles-tmux-lifecycle.XXXXXX)"
socket_path="${test_root}/tmux.sock"
server_started=0

cleanup() {
	if [[ "${server_started}" -eq 1 ]]; then
		if ! tmux -S "${socket_path}" kill-server >/dev/null 2>&1; then
			echo "tmux lifecycle cleanup: could not stop ${socket_path}; leaving socket reachable" >&2
			return
		fi
		server_started=0
	fi
	rm -f -- "${socket_path}"
	rm -rf -- "${test_root}"
}
trap cleanup EXIT

XDG_CONFIG_HOME="${repo_root}/home/.config" \
		tmux -S "${socket_path}" -f "${repo_root}/home/.config/tmux/tmux.conf" \
		new-session -d -s contract -c "${repo_root}" "sleep 30"
server_started=1

# z4h defaults start-tmux to isolated when the setting is absent.
if ! rg -Fq "zstyle ':z4h:' start-tmux no" \
	"${repo_root}/home/.config/zsh/.zshrc"; then
	echo "tmux lifecycle contract: z4h automatic tmux startup is not explicitly disabled" >&2
	exit 1
fi

default_terminal="$(tmux -S "${socket_path}" show-options -gv default-terminal)"
if ! infocmp -1 -x "${default_terminal}" 2>/dev/null | rg -q '^\s*(ritm|sitm)='; then
	echo "tmux lifecycle contract: default-terminal ${default_terminal} has no italic capability (sitm/ritm); tmux will render italics as reverse video" >&2
	exit 1
fi

create_titled_window() {
	local title="$1" window_id pane_id
	window_id="$(
		tmux -S "${socket_path}" new-window -d -P -F '#{window_id}' \
			-t contract: -c "${repo_root}" "sleep 30"
	)"
	pane_id="$(tmux -S "${socket_path}" list-panes -t "${window_id}" -F '#{pane_id}')"
	tmux -S "${socket_path}" select-pane -t "${pane_id}" -T "${title}"
	printf '%s\n' "${window_id}"
}

nvim_window="$(create_titled_window 'nvim')"
working_window="$(create_titled_window '⠴ Claude contract')"
idle_window="$(create_titled_window '✳ Claude contract')"
server_pid="$(tmux -S "${socket_path}" display-message -p '#{pid}')"

TMUX="${socket_path},${server_pid},0" CLAUDE_TEAMMATE_WARN=999 \
	"${repo_root}/home/.config/tmux/scripts/claude-pane-monitor.sh" >/dev/null

assert_window_state() {
	local window_id="$1" expected="$2" label="$3" actual
	actual="$(tmux -S "${socket_path}" show-option -wqv -t "${window_id}" @claude_state)"
	if [[ "${actual}" != "${expected}" ]]; then
		echo "tmux lifecycle contract: ${label} state expected '${expected}', got '${actual}'" >&2
		exit 1
	fi
}

assert_window_state "${nvim_window}" "" "arbitrary nvim title"
assert_window_state "${working_window}" "working" "braille working title"
assert_window_state "${idle_window}" "idle" "star waiting title"

handlers_json="$(yq -p toml -o json '[.resources[].value.handlers // {} | to_entries[] | .value]' "${repo_root}/dfm-module-core.toml")"
hook_budget_secs="$(
	source "${repo_root}/home/.claude/hooks/lib/reap-budget.sh"
	echo $((REAP_MAX_TIMEOUT_SECS + REAP_PAYLOAD_READ_SECS + REAP_TERM_GRACE_SECS))
)"
for event_hook in SessionEnd:agent-reap-session-end.sh Stop:agent-reap-stop.sh; do
	if ! jq -e --argjson budget "${hook_budget_secs}" --arg event "${event_hook%%:*}" --arg hook "${event_hook#*:}" '
	  [.[] | select(.event == $event and (.argv[0] | endswith("/" + $hook)))]
	  | length == 1 and (.[0].timeout | type == "number" and . > $budget)
	' <<<"${handlers_json}" >/dev/null; then
		echo "tmux lifecycle contract: ${event_hook%%:*} timeout must leave room for the watchdog" >&2
		exit 1
	fi
done
if jq -e '.[] | select(.event == "SubagentStop" and (.argv[0] | test("agent-reap")))' \
	<<<"${handlers_json}" >/dev/null; then
	echo "tmux lifecycle contract: SubagentStop never carries parent_session_id; no reap hook belongs there" >&2
	exit 1
fi

hook_home="${test_root}/hook-home"
fake_bin="${test_root}/fake-bin"
mkdir -p "${hook_home}/.claude/teams/session-deadbeef" "${fake_bin}"
cat >"${fake_bin}/agent-reap" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >"${HOME}/agent-reap-args"
printf '%s\n' "$$" >"${HOME}/agent-reap-pid"
trap 'exit 0' TERM INT
/bin/sleep 30
SH
chmod +x "${fake_bin}/agent-reap"

SECONDS=0
printf '%s\n' '{"session_id":"deadbeef-0000-0000-0000-000000000000"}' | \
	HOME="${hook_home}" \
	PATH="${fake_bin}:/usr/bin:/bin" \
	AGENT_REAP_HOOK_TIMEOUT_SECS=1 \
	"${repo_root}/home/.claude/hooks/agent-reap-session-end.sh"
hook_elapsed="${SECONDS}"

if (( hook_elapsed >= 8 )); then
	echo "tmux lifecycle contract: portable hook watchdog took ${hook_elapsed}s" >&2
	exit 1
fi
if [[ "$(<"${hook_home}/agent-reap-args")" != "reap --team deadbeef --kill" ]]; then
	echo "tmux lifecycle contract: SessionEnd hook invoked the wrong agent-reap command" >&2
	exit 1
fi
if [[ ! -d "${hook_home}/.claude/teams/session-deadbeef" ]]; then
	echo "tmux lifecycle contract: timed-out SessionEnd hook removed team state" >&2
	exit 1
fi
if ! rg -Fq 'timed out after 1s; terminating worker group' \
	"${hook_home}/.claude/logs/agent-reap-session-end.log"; then
	echo "tmux lifecycle contract: portable hook watchdog did not report its timeout" >&2
	exit 1
fi
hook_worker_pid="$(<"${hook_home}/agent-reap-pid")"
if kill -0 "${hook_worker_pid}" >/dev/null 2>&1; then
	echo "tmux lifecycle contract: timed-out agent-reap worker ${hook_worker_pid} survived" >&2
	exit 1
fi

mkdir -p "${hook_home}/.claude/teams/session-livecafe"
rm -f -- "${hook_home}/agent-reap-args"
SECONDS=0
printf '%s\n' '{"hook_event_name":"Stop","session_id":"livecafe-0000-0000-0000-000000000000"}' | \
	HOME="${hook_home}" \
	PATH="${fake_bin}:/usr/bin:/bin" \
	AGENT_REAP_HOOK_TIMEOUT_SECS=1 \
		"${repo_root}/home/.claude/hooks/agent-reap-stop.sh"
if (( SECONDS >= 3 )); then
	echo "tmux lifecycle contract: Stop hook blocked the lead for ${SECONDS}s" >&2
	exit 1
fi
wait_for_file() {
	local path="$1" deadline=$((SECONDS + 10))
	while ((SECONDS < deadline)); do
		[[ -s "$path" ]] && return 0
		sleep 0.1
	done
	return 1
}
if ! wait_for_file "${hook_home}/agent-reap-args"; then
	echo "tmux lifecycle contract: detached Stop worker never ran" >&2
	exit 1
fi
if [[ "$(<"${hook_home}/agent-reap-args")" != "reap --live-team livecafe --kill" ]]; then
	echo "tmux lifecycle contract: Stop hook invoked the wrong agent-reap command" >&2
	exit 1
fi
watchdog_deadline=$((SECONDS + 10))
while ((SECONDS < watchdog_deadline)); do
	rg -Fq 'agent-reap Stop hook: timed out after 1s; terminating worker group' \
		"${hook_home}/.claude/logs/agent-reap-stop.log" && break
	sleep 0.1
done
if ! rg -Fq 'agent-reap Stop hook: timed out after 1s; terminating worker group' \
	"${hook_home}/.claude/logs/agent-reap-stop.log"; then
	echo "tmux lifecycle contract: Stop hook watchdog did not report its timeout" >&2
	exit 1
fi

rm -f -- "${hook_home}/agent-reap-args"
printf '%s\n' '{"hook_event_name":"Stop","session_id":"cafef00d-0000-0000-0000-000000000000"}' | \
	HOME="${hook_home}" \
	PATH="${fake_bin}:/usr/bin:/bin" \
		"${repo_root}/home/.claude/hooks/agent-reap-stop.sh"
sleep 0.5
if [[ -e "${hook_home}/agent-reap-args" ]]; then
	echo "tmux lifecycle contract: Stop hook ran agent-reap for a session without a team" >&2
	exit 1
fi

missing_lib_home="${test_root}/missing-lib-home"
mkdir -p "${missing_lib_home}/.claude/teams/session-livecafe"
cp "${repo_root}/home/.claude/hooks/agent-reap-stop.sh" "${test_root}/orphan-hook.sh"
printf '%s\n' '{"hook_event_name":"Stop","session_id":"livecafe-0000-0000-0000-000000000000"}' | \
	HOME="${missing_lib_home}" \
	PATH="${fake_bin}:/usr/bin:/bin" \
	"${test_root}/orphan-hook.sh"
if ! rg -Fq 'missing hook lib' \
	"${missing_lib_home}/.claude/logs/agent-reap-stop.log"; then
	echo "tmux lifecycle contract: hook with no lib dir failed silently" >&2
	exit 1
fi

rg -Fq '[Tmux runtime lifecycle](./tmux-runtime-lifecycle.md)' \
	"${repo_root}/docs/ai-tools/README.md"

if ! tmux -S "${socket_path}" kill-server >/dev/null 2>&1; then
	echo "tmux lifecycle contract: could not stop isolated server ${socket_path}" >&2
	exit 1
fi
server_started=0
rm -f -- "${socket_path}"
if [[ -e "${socket_path}" ]]; then
	echo "tmux lifecycle contract: isolated socket leaked at ${socket_path}" >&2
	exit 1
fi

echo "tmux-lifecycle-contract: explicit startup, pane state, bounded hook, and socket cleanup passed"
