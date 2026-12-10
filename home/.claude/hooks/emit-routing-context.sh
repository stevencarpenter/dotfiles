#!/usr/bin/env bash
set -euo pipefail

CACHE="${CLAUDE_ROUTING_CACHE:-$HOME/.cache/agent-routing/context.md}"

if [[ -r "$CACHE" ]]; then
  cat "$CACHE"
fi
exit 0
