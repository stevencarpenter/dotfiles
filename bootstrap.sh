#!/usr/bin/env bash
# Bootstrap a fresh Mac for this dotfiles-manager checkout.
# Idempotent: safe to re-run. First run only; after it, `dfm sync` manages the machine.
set -euo pipefail

# Resolve the physical checkout path. When bootstrap is invoked through the
# ~/.dotfiles symlink, plain `pwd` preserves that logical path and can otherwise
# replace the link with a self-reference (`~/.dotfiles -> ~/.dotfiles`).
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

# Map the machine's LocalHostName to a profile name. The matcher list is
# shared across every host-resolving script; add machines in
# scripts/host-detect.sh only.
# shellcheck source=scripts/host-detect.sh
source "${REPO_ROOT}/scripts/host-detect.sh"

# ── 0. Xcode Command Line Tools ──────────────────────────────────────────
# Homebrew and native builds need them first. Idempotent: no-op if already installed/accepted.
if ! xcode-select -p >/dev/null 2>&1; then
  echo "==> Installing Xcode Command Line Tools ..."
  xcode-select --install || true
  echo "    Finish the GUI installer, then re-run ./bootstrap.sh."
  exit 0
fi
sudo xcodebuild -license accept 2>/dev/null || true

# ── 1. Resolve host profile (arg > LocalHostName map > prompt) ───────────
HOST="${1:-$(detect_host || true)}"
if [ -z "${HOST:-}" ]; then
  echo "Could not auto-detect host from LocalHostName."
  read -r -p "Enter host profile (personal-mac): " HOST
fi
if [ ! -f "$REPO_ROOT/dfm/profiles/$HOST.toml" ]; then
  echo "error: no profile at dfm/profiles/$HOST.toml" >&2
  exit 1
fi
echo "==> Using host profile: $HOST"

# ── 2. ~/.dotfiles symlink (the root every managed link resolves through) ─
if [ "$REPO_ROOT" = "$HOME/.dotfiles" ]; then
  # The repository itself is already checked out at the canonical location.
  :
elif [ "$(readlink "$HOME/.dotfiles" 2>/dev/null || true)" != "$REPO_ROOT" ]; then
  echo "==> Linking $HOME/.dotfiles -> $REPO_ROOT"
  ln -sfn "$REPO_ROOT" "$HOME/.dotfiles"
fi

# ── 3. Homebrew and the Brewfile ─────────────────────────────────────────
# DOTFILES_BREW_BIN is for test isolation; runtime scripts require /opt/homebrew.
BREW_BIN="${DOTFILES_BREW_BIN:-/opt/homebrew/bin/brew}"
if [ ! -x "$BREW_BIN" ]; then
  echo "==> Installing Homebrew ..."
  # Download separately so set -e catches curl failures.
  # An explicit XXXXXX template works with both BSD and GNU mktemp.
  brew_install_sh="$(mktemp "${TMPDIR:-/tmp}/homebrew-install.XXXXXX")"
  curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$brew_install_sh"
  NONINTERACTIVE=1 /bin/bash "$brew_install_sh"
  rm -f "$brew_install_sh"
else
  echo "==> Homebrew already installed: $("$BREW_BIN" --version | head -1)"
fi
# brew is not on PATH in a fresh login shell yet. The eval reaches only this
# process; the printed steps tell the parent shell to do the same.
case ":$PATH:" in
  *":$(dirname "$BREW_BIN"):"*) brew_on_path=1 ;;
  *) brew_on_path=0 ;;
esac
eval "$("$BREW_BIN" shellenv)" 2>/dev/null || true
echo "==> Installing the Brewfile (just, uv and the rest) ..."
DOTFILES_HOST="$HOST" "$REPO_ROOT/scripts/brew-sync.sh"

# ── 3b. mise ─────────────────────────────────────────────────────────────
# The official installer puts mise at ~/.local/bin/mise; dfm sync then runs
# `mise self-update`. The Homebrew build is not used: it cannot verify npm
# provenance or GitHub attestations (jdx/mise#16409). dfm searches
# /opt/homebrew/bin before ~/.local/bin, so a Homebrew mise left from an older
# Brewfile is removed after the official one is in place.
if [ ! -x "$HOME/.local/bin/mise" ]; then
  echo "==> Installing mise ..."
  mise_install_sh="$(mktemp "${TMPDIR:-/tmp}/mise-install.XXXXXX")"
  curl -fsSL https://mise.run -o "$mise_install_sh"
  sh "$mise_install_sh"
  rm -f "$mise_install_sh"
fi
if "$BREW_BIN" list --formula mise >/dev/null 2>&1; then
  echo "==> Removing the Homebrew mise (replaced by ~/.local/bin/mise) ..."
  "$BREW_BIN" uninstall mise
fi

# ── 4. rustup ────────────────────────────────────────────────────────────
# The manager's installer builds from a pinned Rust toolchain staged out of
# ~/.rustup (docs/m5-cutover.md section 1). Nothing in the Brewfile installs rustup.
if ! command -v rustup >/dev/null 2>&1 && [ ! -x "$HOME/.cargo/bin/rustup" ]; then
  echo "==> Installing rustup ..."
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y ||
    echo "warning: rustup install failed; install it before staging the toolchain" >&2
fi

# ── 5. dfm (the manager) ─────────────────────────────────────────────────
# The manager is installed from its own repository (docs/m5-cutover.md section 1).
# It is not a Homebrew package, so this script stops here and prints the steps.
echo
echo "==> Done. Remaining steps:"
if [ "$brew_on_path" -eq 0 ]; then
  echo "    0. Put Homebrew on this shell's PATH (DFM links .zshenv in step 4):"
  echo "       eval \"\$($BREW_BIN shellenv)\""
fi
if command -v dfm >/dev/null 2>&1; then
  echo "    dfm is installed: $(command -v dfm)"
else
  echo "    1. Stage the pinned Rust toolchain and install dfm from its"
  echo "       repository: docs/m5-cutover.md section 1 names the toolchain version,"
  echo "       the staging copy and the commit to install."
fi
if [ -e "$HOME/.config/dotfiles-manager/machine.toml" ]; then
  echo "    This machine is bound: $HOME/.config/dotfiles-manager/machine.toml"
else
  echo "    2. Bind this machine to its profile (plan needs a binding):"
  echo "       dfm bind --profile $HOME/.dotfiles/dfm/profiles/$HOST.toml --machine-id <id>"
fi
echo "    3. Grant the dotfiles origin once. This run prints the plan and stops:"
echo "       dfm sync --root $HOME/.dotfiles --trust-origin ssh://git@github.com/stevencarpenter/dotfiles"
echo "    4. dfm sync                           # links, packages, secrets, services, updaters"
echo "       Run 'dfm sync' daily. Check with 'dfm doctor' and 'dfm status'."
echo "    5. One-time commands that dfm sync does not run:"
echo "       scripts/launch-agents.sh load      # load the maxfiles LaunchAgent now; launchd loads it at login"
echo "       scripts/tiling-reload.sh           # when the profile selects the tiling module; restarts sketchybar"
echo
echo "    Manual first-run steps (TCC-protected, cannot be scripted):"
echo "      - Accessibility → Display → Reduce transparency"
echo "      - Keyboard → Modifier Keys → remap Caps Lock"
echo "      - Privacy & Security → Accessibility: grant AeroSpace + SketchyBar"
