#!/usr/bin/env zsh

function burp() {
    local failed=()
    claude update     || failed+=('claude')
    codex update      || failed+=('codex')
    opencode upgrade  || failed+=('opencode')
    brew update       || failed+=('brew update')
    brew upgrade -y   || failed+=('brew upgrade')
    npx skills update || failed+=('skills update')

    if (( $#failed )); then
        print -u2 "burp: failed: ${failed[*]}"
        return 1
    fi
    print 'burp: ok'
}

if [[ -f "$HOME/.local/share/hippo-brain/shell/hippo.zsh" ]]; then
    source "$HOME/.local/share/hippo-brain/shell/hippo-env.zsh"
    source "$HOME/.local/share/hippo-brain/shell/hippo.zsh"
fi

# pnpm
export PNPM_HOME="/Users/carpenter/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

if [[ -d "$HOME/Library/Android/sdk" ]]; then
    export ANDROID_HOME="$HOME/Library/Android/sdk"
    path=("$ANDROID_HOME/platform-tools" "$ANDROID_HOME/emulator" $path)
fi

check-arch() {
  local tools=(node python3 go rustc java ruby)
  local found_issue=0
  for t in "${tools[@]}"; do
    local bin
    bin=$(command -v "$t" 2>/dev/null) || continue
    local arch
    arch=$(file "$bin" | rg -o 'arm64|x86_64' | head -1)
    if [[ "$arch" == "x86_64" ]]; then
      echo "⚠️  $t ($bin): x86_64: running under Rosetta"
      found_issue=1
    elif [[ "$arch" == "arm64" ]]; then
      echo "✅ $t ($bin): arm64"
    else
      echo "?  $t ($bin): unknown arch ($arch)"
    fi
  done
  if (( found_issue == 0 )); then
    echo "All checked binaries are native ARM64."
  fi
}

