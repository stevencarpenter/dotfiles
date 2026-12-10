#!/usr/bin/env bash
set -euo pipefail

PER_USER_CACHE="${XDG_CACHE_HOME:-$HOME/Library/Caches}"
WORKDIR="${HIPPO_PW_WORKDIR:-$PER_USER_CACHE/screenshot-bug-hunt-pw}"

secure_workdir() {
  local dir="$1" owner
  mkdir -p "$dir"
  chmod 700 "$dir"
  owner="$(stat -f '%u' "$dir" 2>/dev/null || stat -c '%u' "$dir" 2>/dev/null || echo -1)"
  if [[ "$owner" != "$(id -u)" ]]; then
    echo "Error: $dir is not owned by the current user (owner uid=$owner). Refusing to use it." >&2
    exit 1
  fi
}

secure_workdir "$WORKDIR"

if [[ ! -f "$WORKDIR/package.json" ]]; then
  cat > "$WORKDIR/package.json" <<'EOF'
{
  "name": "screenshot-bug-hunt-pw",
  "private": true,
  "type": "module",
  "dependencies": {
    "playwright": "^1.55.0"
  }
}
EOF
fi

cd "$WORKDIR"

if command -v pnpm >/dev/null 2>&1; then
  pnpm install --silent
else
  npm install --silent
fi

"$WORKDIR/node_modules/.bin/playwright" install chromium >/dev/null 2>&1 || \
  "$WORKDIR/node_modules/.bin/playwright" install chromium

echo "OK: playwright ready at $WORKDIR"
echo "    use --workdir=$WORKDIR if you override the default location."
