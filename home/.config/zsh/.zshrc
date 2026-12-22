autoload -Uz zmv

# Recover a deleted cwd before prompt and completion initialization. On macOS,
# a deleted cwd can pass -d while getcwd failure leaves PWD non-absolute.
[[ $PWD == /* && -d $PWD ]] || cd -q ~ 2>/dev/null

zstyle ':z4h:' auto-update      'yes'
zstyle ':z4h:' auto-update-days '28'

zstyle ':z4h:bindkey' keyboard  'mac'

# Disable z4h's default isolated server per terminal. Start tmux explicitly so
# detaching returns to the outer shell and uses the configured default socket.
zstyle ':z4h:' start-tmux no

zstyle ':z4h:' prompt-at-bottom 'yes'

zstyle ':z4h:' term-shell-integration 'yes'

zstyle ':z4h:autosuggestions' forward-char 'accept'

zstyle ':z4h:fzf-complete' recurse-dirs 'yes'

zstyle ':z4h:ssh:*'                   enable 'no'

z4h install xs5871/p10k-jj-status || return

# Add completion directories before z4h runs compinit. Probe Homebrew prefixes
# directly because brew shellenv has not run yet.
fpath+=(
    /opt/homebrew/share/zsh/site-functions(N-/)
    /usr/local/share/zsh/site-functions(N-/)
)
typeset -U fpath

# zsh 5.9.3 `read -s -d` leaves the TTY in canonical echo mode, so z4h's
# cursor query times out and its reply leaks into the prompt. Set the mode
# here; ZLE already has the TTY in raw mode.
if autoload -Uz +X -- -z4h-get-cursor-pos &&
   functions -c -- -z4h-get-cursor-pos _z4h_get_cursor_pos_orig; then
  function -z4h-get-cursor-pos() {
    local _tty_fd=${_z4h_tty_fd-1} _tty_saved
    # Redirect outside $(...): inside it, fd 1 is a pipe.
    if zle || ! { _tty_saved=$(command stty -g 2>/dev/null) } <&$_tty_fd; then
      _z4h_get_cursor_pos_orig "$@"
      return
    fi
    {
      command stty -icanon -echo <&$_tty_fd
      _z4h_get_cursor_pos_orig "$@"
    } always {
      command stty $_tty_saved <&$_tty_fd
    }
  }
fi

# After this point console I/O is unavailable until Zsh
# is fully initialized. Everything that requires user interaction or can
# perform network I/O must be done above. Everything else is best done below.
z4h init || return
z4h source xs5871/p10k-jj-status/p10k-jj-status.plugin.zsh

source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/lib/eval-cache.zsh"

if [[ $OSTYPE == darwin* ]]; then
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [[ -x $brew_bin ]]; then
      zcached brew-shellenv "$brew_bin" "$brew_bin" shellenv
      break
    fi
  done
  unset brew_bin
fi

# Exclude mise shims when none resolve. Dangling shims enter zsh's command hash
# but fail =cmd expansion during z4h completion setup, aborting initialization.
# Use an array glob: [[ -n pattern ]] tests literal text without glob expansion.
_mise_shim_dir=$HOME/.local/share/mise/shims
_mise_shims_ok=($_mise_shim_dir/*(N-*[1]))
_mise_shims_any=($_mise_shim_dir/*(N[1]))
_mise_shim_path=()
if (( ${#_mise_shims_ok} )); then
    _mise_shim_path=($_mise_shim_dir)
elif (( ${#_mise_shims_any} )); then
    print -u2 "mise: every shim in $_mise_shim_dir is broken, run 'mise reshim' (or remove the dir if mise is gone)"
fi

path=(
    $HOME/.opencode/bin
    $HOME/.local/bin
    $_mise_shim_path
    ${HOMEBREW_PREFIX:-/opt/homebrew}/opt/libpq/bin(N-/)
    "/Applications/IntelliJ IDEA.app/Contents/MacOS"
    $HOME/.amp/bin
    $HOME/go/bin
    $HOME/.bun/bin
    $path
)

typeset -U path

export PATH

unset _mise_shim_dir _mise_shims_ok _mise_shims_any _mise_shim_path

export GPG_TTY=$TTY
export ENABLE_LSP_TOOL=1

ulimit -n 65536

z4h source ~/.env.zsh

alias gfp='git fetch --all --prune && git pull'
alias gss='git status -sb'
alias gpl='gh pr list'

function crust() {
  if (( $# > 0 )); then
    if (( $# != 1 )) || [[ $1 != --update ]]; then
      print -u2 'Usage: crust [--update]'
      return 2
    fi
    cargo update --verbose || return
  fi

  cargo fmt --all &&
    cargo check --all &&
    cargo clippy --all-targets --all-features --fix --allow-dirty -- -D warnings &&
    cargo test --workspace
}

alias uvsl='uv sync --dev && uv lock'

alias mr='mise run'

alias docker-clean-unused='docker system prune --all --force --volumes'
alias docker-clean-all='docker stop $(docker container ls -a -q) 2>/dev/null; docker rm -f $(docker container ls -a -q) 2>/dev/null; docker system prune -a -f --volumes'

alias v='nvim'
alias vi='nvim'
alias vim='nvim'
alias nano='nvim'
alias emacs='nvim'

if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons'
  alias la='eza -lah --icons --git'
  alias ll='eza -lah --icons --git --total-size'

  # Always pass an explicit path: eza 0.23 returns empty with
  # --git-ignore when no path is given.
  _eza_tree() {
    local level=$1; shift
    local flags=() paths=() show_all=0 a
    for a in "$@"; do
      case $a in
        --all) show_all=1 ;;
        -*)    flags+=("$a") ;;
        *)     paths+=("$a") ;;
      esac
    done
    (( ${#paths[@]} == 0 )) && paths=(.)
    local target_ignored=0 p
    for p in "${paths[@]}"; do
      if git check-ignore -q "$p" 2>/dev/null; then
        target_ignored=1; break
      fi
    done
    local git_filter=()
    (( show_all || target_ignored )) || git_filter=(--git-ignore)
    eza -lah --icons --git --tree --level="$level" "${git_filter[@]}" "${flags[@]}" "${paths[@]}"
  }
  lt()  { _eza_tree 2 "$@"; }
  las() { _eza_tree 3 --sort=size --total-size "$@"; }
else
  alias ls='command ls'
fi

alias tree='tree -a -I .git'
alias sed='gsed'
alias teeclip='tee >(pbcopy)'

alias k='kubectl'
alias s='stevectl'
alias lzg='lazygit'
alias tig='git log --reverse'
alias lzd='lazydocker'
alias projects='cd ~/projects/'
alias programs='cd ~/programs/'
alias dots='cd ~/.dotfiles/'
alias zshrc='nvim $ZDOTDIR/.zshrc'
alias zprofile='nvim $ZDOTDIR/.zprofile'
alias ez='eval "$(tmux show-environment -g -s)" && exec zsh'

function wtlog() { tail -f "$(wt config state logs get --hook="$1")"; }

z4h bindkey z4h-backward-kill-word  Ctrl+Backspace     Ctrl+H
z4h bindkey z4h-backward-kill-zword Ctrl+Alt+Backspace

z4h bindkey undo Ctrl+/ Shift+Tab
z4h bindkey redo Alt+/

z4h bindkey z4h-cd-back    Alt+Left
z4h bindkey z4h-cd-forward Alt+Right
z4h bindkey z4h-cd-up      Alt+Up
z4h bindkey z4h-cd-down    Alt+Down

function c() {
  emulate -L zsh
  setopt pipefail

  if (( $# == 0 )); then
    echo "Usage: c <command> [args...]" >&2
    return 2
  fi

  local tmpfile
  tmpfile="$(mktemp -t zshcap.XXXXXX)" || return 1

  local cmd="$*"
  local cwd="${PWD/#$HOME/~}"

  "$@" 2>&1 | tee "$tmpfile"
  local rc=${pipestatus[1]}

  {
    print -r -- "$cwd$ $cmd"
    cat "$tmpfile"
  } | pbcopy

  rm -f "$tmpfile"
  return $rc
}

function md() {
  if (( $# != 1 )); then
    echo "Usage: md <directory>" >&2
    return 2
  fi
  mkdir -p -- "$1" && cd -- "$1"
}

function goops() {
  local branch n=1 squash=0
  while (( $# )); do
    case "$1" in
      --squash) squash=1 ;;
      -*) echo "goops: unknown flag: $1" >&2; return 2 ;;
      *)
        if [[ -z "$branch" ]]; then
          branch="$1"
        elif [[ "$1" =~ ^[0-9]+$ ]]; then
          n="$1"
        else
          echo "goops: unexpected arg: $1" >&2; return 2
        fi
        ;;
    esac
    shift
  done
  if [[ -z "$branch" ]]; then
    echo "Usage: goops <new-branch> [N] [--squash]" >&2
    return 2
  fi
  if (( n < 1 )); then
    echo "goops: N must be >= 1" >&2
    return 2
  fi
  local source_branch
  source_branch=$(git symbolic-ref --short HEAD 2>/dev/null) || {
    echo "goops: not on a branch" >&2
    return 1
  }
  if ! git rev-parse --verify --quiet "HEAD~$n" >/dev/null; then
    echo "goops: cannot reach HEAD~$n on $source_branch" >&2
    return 1
  fi
  if ! git diff-index --quiet HEAD -- 2>/dev/null; then
    echo "goops: refusing to move commits: the hard reset would destroy uncommitted changes:" >&2
    git status --short --untracked-files=no >&2
    echo "goops: commit or stash them first" >&2
    return 1
  fi
  git branch "$branch" && git reset --hard "HEAD~$n" && git checkout "$branch" || return
  if (( squash )); then
    git reset --soft "$source_branch" && git commit
  fi
}

function gmfp() {
  if (( $# > 1 )); then
    echo "Usage: gmfp [new-branch]" >&2
    return 2
  fi
  local default
  default=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')
  if [[ -z "$default" ]]; then
    for b in main master; do
      if git show-ref --verify --quiet "refs/remotes/origin/$b"; then
        default=$b
        break
      fi
    done
  fi
  if [[ -z "$default" ]]; then
    echo "gmfp: could not determine default branch" >&2
    return 1
  fi
  git checkout "$default" && git fetch --all && git pull || return
  if (( $# == 1 )); then
    git checkout -b "$1"
  fi
}

typeset -ga _gcam_claude_args=(
  -p --model claude-haiku-5-5 --no-session-persistence --disable-slash-commands
  --tools Bash --allowedTools 'Bash(git status:*)' 'Bash(git diff:*)' 'Bash(git log:*)'
)

function gcam() {
  if ! command -v claude >/dev/null 2>&1; then
    echo "gcam: 'claude' CLI not found in PATH" >&2
    return 127
  fi
  local msg rc out
  out="$(mktemp "${TMPDIR:-/tmp}/gcam-message.XXXXXX")" || return
  claude "${_gcam_claude_args[@]}" -- \
    "generate commit message and only return the message in plaintext with no quoting, newlines, emoji, or formatting. Strictly plaintext formatted for direct use as a conventional commit compliant git commit message. The commit should encompass all current changes in the repo, so consider all changed files and their diffs when generating the message. Keep it concise, ideally under 72 characters, but include enough detail to be informative. Do not include any metadata, explanations, or formatting: just the raw commit message text." >"$out" 2>/dev/null
  rc=$?
  msg="$(<"$out")"
  rm -f "$out"
  if (( rc != 0 )); then
    echo "gcam: claude exited with status $rc; aborting commit" >&2
    return $rc
  fi
  msg="${msg#"${msg%%[![:space:]]*}"}"
  msg="${msg%"${msg##*[![:space:]]}"}"
  if [[ -z "$msg" ]]; then
    echo "gcam: claude returned an empty message; aborting commit" >&2
    return 1
  fi
  git commit -am "$msg"
}

function gcamp() {
  gcam && git push
}

function gcampr() {
  local branch base remote merge_base out pr title body changes pr_list pr_number rc
  branch=$(git branch --show-current) || return
  if [[ -z "$branch" ]]; then
    echo "gcampr: cannot create a PR from a detached HEAD" >&2
    return 1
  fi
  base=$(git config --get "branch.$branch.gh-merge-base" 2>/dev/null)
  [[ -n "$base" ]] || base=$(gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name') || return
  if [[ "$branch" == "$base" ]]; then
    echo "gcampr: refusing to create a PR from the base branch ($base)" >&2
    return 1
  fi

  changes=$(git status --porcelain --untracked-files=no) || return
  if [[ -n "$changes" ]]; then
    gcamp || return
  else
    git push || return
  fi
  remote=$(git config --get "branch.$branch.remote") || remote=origin
  git fetch --quiet "$remote" "$base" || return
  merge_base=$(git merge-base FETCH_HEAD HEAD) || return
  pr_list=$(gh-axi pr list --state open --head "$branch" --limit 2) || return
  pr_number=$(sed -nE 's/^  ([0-9]+),.*/\1/p' <<< "$pr_list")
  if [[ "$pr_number" == *$'\n'* ]]; then
    echo "gcampr: multiple open PRs found for $branch; refusing to choose one" >&2
    return 1
  fi
  out=$(mktemp "${TMPDIR:-/tmp}/gcampr-message.XXXXXX") || return
  claude "${_gcam_claude_args[@]}" --effort medium -- \
    "Inspect git diff $merge_base...HEAD and git log $merge_base..HEAD. Return only a concise, accurate PR title on the first line, one blank line, then a concise Markdown description of the actual changes in 1-3 bullets. Describe the whole branch, not just the last commit. Do not claim tests ran unless you can verify they did." >"$out" 2>/dev/null
  rc=$?
  pr="$(<"$out")"
  if (( rc != 0 )); then
    rm -f "$out"
    echo "gcampr: claude exited with status $rc; PR not created or updated" >&2
    return $rc
  fi
  title="${pr%%$'\n'*}"
  body="${pr#*$'\n'}"
  body="${body#$'\n'}"
  if [[ "$pr" != *$'\n'* || "$title" != *[![:space:]]* || "$body" != *[![:space:]]* ]]; then
    rm -f "$out"
    echo "gcampr: claude returned no title or description; PR not created or updated" >&2
    return 1
  fi
  print -r -- "$body" > "$out"
  if [[ -n "$pr_number" ]]; then
    gh-axi pr edit "$pr_number" --title "$title" --body-file "$out"
  else
    gh-axi pr create --base "$base" --title "$title" --body-file "$out"
  fi
  rc=$?
  rm -f "$out"
  return $rc
}

function copyfile() {
  if ! tee "$1" >(pbcopy); then
    echo "Error: Failed to write file or copy to clipboard" >&2
    return 1
  fi
}

function _with_project_venv() {
  local bin
  bin=$(command -v -- "$1") || {
    echo "_with_project_venv: '$1' not found on PATH" >&2
    return 127
  }
  if [[ -x .venv/bin/python ]]; then
    (
      export VIRTUAL_ENV="$PWD/.venv"
      export PATH="$VIRTUAL_ENV/bin:$PATH"
      unset PYTHONHOME
      "$bin" "${@:2}"
    )
  else
    "$bin" "${@:2}"
  fi
}

function _audit_token_usage() {
  local wrapper_name="$1"
  local provider="$2"
  local use_cwd="$3"

  if ! command -v token-auditor >/dev/null 2>&1; then
    echo "${wrapper_name}: token-auditor not installed (uv tool install git+https://github.com/stevencarpenter/token-auditor)" >&2
    return 0
  fi

  local -a audit_cmd=(token-auditor --provider "$provider")
  if [[ "$use_cwd" == "1" ]]; then
    audit_cmd+=(--cwd "$PWD")
  fi
  "${audit_cmd[@]}" || echo "${wrapper_name}: failed to print session usage audit" >&2
}

function codax() {
  _with_project_venv codex "$@"
  local rc=$?
  _audit_token_usage codax codex 0
  return $rc
}

function claade() {
  _with_project_venv claude "$@"
  local rc=$?
  _audit_token_usage claade claude 1
  return $rc
}

function opencade() {
  _with_project_venv opencode "$@"
  local rc=$?
  _audit_token_usage opencade opencode 1
  return $rc
}

function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
}

function sip_holder() {
  local pid
  pid=$(ioreg -l -w 0 | rg -o 'kCGSSessionSecureInputPID"=([0-9]+)' -r '$1' | head -1)
  if [[ -n "$pid" && "$pid" != "0" ]]; then
    printf 'SecureInput held by PID %s: %s\n' "$pid" "$(ps -p "$pid" -o comm= 2>/dev/null)"
  else
    printf 'SecureInput: not held\n'
  fi
}

command -v zoxide >/dev/null 2>&1 && zcached zoxide-init "$(command -v zoxide)" zoxide init --cmd cd zsh

unset ATUIN_TMUX_POPUP
# -k on the config: `atuin init zsh` reads config.toml and bakes the [tmux]
# decision into the script it emits, so the config is a cache input alongside
# the binary. Without it, a config change never invalidates the cache.
command -v atuin >/dev/null 2>&1 &&
  zcached -k "${XDG_CONFIG_HOME:-$HOME/.config}/atuin/config.toml" \
    atuin-init "$(command -v atuin)" atuin init zsh

_zsh_lazy_load_completions() {
  add-zsh-hook -d precmd _zsh_lazy_load_completions 2>/dev/null || true

  # ${+_comps} indicates whether z4h has run compinit; an autoloaded function alone does not.
  if (( ! ${+_comps} )); then
    autoload -Uz +X compinit && compinit
    autoload -Uz +X bashcompinit && bashcompinit
  fi

  compdef _directories md
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_lazy_load_completions

source ~/.orbstack/shell/init.zsh 2>/dev/null || :

if [[ -d "${ZDOTDIR}/profile.d" ]]; then
    for file in "${ZDOTDIR}"/profile.d/*.zsh(N); do
        source "$file"
    done
fi

if command -v wt >/dev/null 2>&1; then zcached wt-shell-init "$(command -v wt)" command wt config shell init zsh; fi

if command -v dfm >/dev/null 2>&1; then zcached dfm-completions "$(command -v dfm)" command dfm completions zsh; fi

if command -v mise >/dev/null 2>&1; then
  mise() {
    if [[ -z "${MISE_SHELL-}" ]]; then
      eval "$(command mise activate zsh)"
      unfunction mise 2>/dev/null || true
    fi
    command mise "$@"
  }
fi

