# Shell, Git and GitHub CLI

Each entry names a file and a setting, then gives the reason for the setting.

## zsh

- `home/.config/zsh/lib/eval-cache.zsh` `zcached`: The cache stamp holds one `mtime:size` pair
  per input, at one-second resolution. Pass `-k` for each config file that changes the emitted
  init script. To force a full refresh, delete `~/.cache/zsh-eval-cache`.
- `home/.config/zsh/.zshrc` `unset ATUIN_TMUX_POPUP`: A shell started in tmux inherits this
  variable from the pane, so the shell unsets it and `config.toml` controls the popup. Homebrew
  owns atuin. The shell does not source `~/.atuin/bin/env`, because that file puts an unmanaged
  binary first on `PATH`.
- `home/.config/zsh/.zshrc` `_z4h_get_cursor_pos_orig`: zsh 5.9.3 changed `read -s` and `read -d`
  to set the terminal mode only when `SHTTY == readfd`, which is false for a normal `read`. The
  z4h cursor query then waits 5 seconds and leaves `;1R` at the prompt. The wrapper sets the mode
  with `stty`. Remove it when zsh or z4h fixes the query.
- `home/.config/zsh/lib/read-silent.zsh` `read`: zsh 5.9.3 echoes input to `read -s`. It contains
  upstream change 51969 without its repair, 52468. `.zshenv` loads this function for each 5.9.x
  patch release, in scripts too. It does not cover `builtin read -s` or `zsh -f`.
  `homebrew/Formula/zsh-patched.rb` repairs those; this function stays for a host with the stock
  build. Remove it when a release contains 52468.
- `home/.config/zsh/.zshrc` `_with_project_venv`: The wrapper resolves the CLI before it puts
  the project `.venv/bin` first on `PATH`, so a shim in the repository cannot replace the CLI.
  It sets `PATH` and `VIRTUAL_ENV` and does not run the repository's `activate` script.
- `home/.config/zsh/.zshrc` `ulimit -n 65536`: The maxfiles LaunchAgent
  (`home/Library/LaunchAgents/org.carpenter.maxfiles.plist`) sets the limit at boot. The shell
  command covers shells and tmux panes that started before the LaunchAgent set the limit.
- `home/.config/zsh/.zshenv` `-o interactive`: A non-interactive shell (an ssh command, or
  `zsh -c` from a GUI app) returns before `.zshrc` builds `PATH`. This line adds the tool
  directories in the `.zshrc` order: local wrappers such as the `gh` router, mise shims, then
  Homebrew. `scripts/test-zshenv-path-order.sh` checks the order.

## Git and Worktrunk

- `home/.config/git/config` `[include]`: Git includes do not expand globs, and Git skips a
  missing include file without an error. The paths start at `~`, because a relative include
  resolves against the realpath of this file in the checkout, and the fragments live in
  `~/.config/external-overlays/git/`. A nested include needs the same anchoring.
- `home/.config/git/config` `includeIf`: The work identity applies only to checkouts under
  `~/work/`. For a checkout elsewhere, `extra.inc` can scope an identity with
  `hasconfig:remote.*.url:`.
- `home/.config/git/config` `mkwt`: The worktree path matches `worktree-path` in
  `home/.config/worktrunk/config.toml`, so `git mkwt` and `wt` put a worktree in the same
  place. The alias starts from `--git-common-dir`, so a run inside a worktree still puts the new
  worktree beside the main checkout.
- `.gitignore` `approvals.toml`: Worktrunk approvals are local trust decisions, keyed by
  repository and exact command. Do not share them. Do not replace them with wildcard approvals for
  clone hooks.
- `home/.config/worktrunk/config.toml` `template-append`: The local commit-message rules are
  appended to the Worktrunk default template. A full template override would fork the upstream
  default and turn off the append layer.

## GitHub CLI

- `home/.local/bin/gh` `GH_HOST`: The wrapper injects `GH_TOKEN` only when gh targets
  github.com, directly or through the `github-dotfiles` SSH alias. A GitHub Enterprise host must
  never receive this unrelated write token. This rule is a security boundary.
- `home/.local/bin/gh` `_GH_ACCOUNT_WRAPPER_SKIP`: A non-empty skip list means that gh came
  back through the PATH fallback of a shim. The wrapper then runs the real gh directly, because a
  second routing pass would run `gh auth token` again on each pass.
- `scripts/test-gh-account-routing.sh` `GH_REPO`: `-R` and `GH_REPO` select the account
  before the origin of the current checkout. Account selection from the origin of `$PWD` would
  authenticate a cross-repository gh-axi call as the wrong account.
