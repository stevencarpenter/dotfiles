# Config reference

Options and defaults come from the tool. This repo records only non-default choices and their
reasons in docs/.

Every local command ran on this Mac. A command marked † needs a running app or server, or
writes tool state. It fails inside the Claude Code sandbox, so run it outside the sandbox.
"None" means that no local command prints options.

## Shell

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| zsh | `home/.zshenv`, `home/.config/zsh/` | `man zshoptions`, `man zshparam`; `zsh -ic setopt` prints the options that differ from the default | https://zsh.sourceforge.io/Doc/Release/Options.html |
| zsh4humans | `home/.config/zsh/.zshrc` | `zsh -ic 'z4h help'` | https://github.com/romkatv/zsh4humans |
| Powerlevel10k | `home/.config/zsh/.p10k.zsh` | None (`p10k` is not defined in `zsh -ic`) | https://github.com/romkatv/powerlevel10k |
| atuin | `home/.config/atuin/config.sync.toml`, `config.local.toml` | `atuin default-config`; `atuin config get --resolved <key>` | https://docs.atuin.sh/latest/configuration/config/ |
| nushell | `home/.config/nushell/config.nu` | None (`nu` is not installed on this Mac) | https://www.nushell.sh/book/configuration.html |
| DuckDB CLI | `home/.duckdbrc` | `duckdb -c "SELECT name, value FROM duckdb_settings()"` | https://duckdb.org/docs/stable/configuration/overview |
| dev-env | `home/.config/dev-container/` | None (`dev-env` is not installed on this Mac) | None public |

## Terminal and tmux

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| Ghostty | `home/.config/ghostty/config` | `ghostty +show-config --default --docs` (all options); `ghostty +show-config` (values in effect) | https://ghostty.org/docs/config/reference |
| tmux | `home/.config/tmux/tmux.conf` | `man tmux`; `tmux show-options -g` †; `tmux list-keys -N` † | https://github.com/tmux/tmux/wiki |
| Rex | `home/.config/rex/init.lua`, `hosts.lua.tpl` | `rex config --help`; `rex config check` | https://www.superlogical.com/rex/docs/customize/config |
| yazi | `home/.config/yazi/` | `ya pkg list` (installed plugins and flavors); `yazi` itself needs a TTY | https://yazi-rs.github.io/docs/configuration/yazi/ |
| tuicr | `home/.config/tuicr/config.toml` | `tuicr --help` | https://github.com/agavra/tuicr |

## Tiling

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| AeroSpace | `home/.config/aerospace/` | `aerospace config --help`; `aerospace config --all-keys` †; `aerospace config --config-path` † | https://nikitabobko.github.io/AeroSpace/guide |
| SketchyBar | `home/.config/sketchybar/` | `man sketchybar`; `sketchybar --query bar` † | https://felixkratz.github.io/SketchyBar/config/bar |
| JankyBorders | `home/.config/borders/bordersrc` | `man borders` | https://github.com/FelixKratz/JankyBorders |
| OmniWM | `home/.config/omniwm/` | `omniwmctl --help`; `omniwmctl query workspaces` †; `~/.config/omniwm/omniwm-config.d.luau` (schema) | https://omniwm.app/config/settings-reference/ |

## Editors

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| Neovim | `home/.config/nvim/` | `nvim +'help options'` | https://neovim.io/doc/user/options.html |
| LazyVim | `home/.config/nvim/lua/`, `lazyvim.json` | `nvim +'help options'` (LazyVim adds no CLI) | https://www.lazyvim.org/configuration |
| IdeaVim | `home/.ideavimrc` | None (runs inside IntelliJ IDEA) | https://github.com/JetBrains/ideavim |

## Git and GitHub

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| Git | `home/.config/git/config`, `.gitignore_global` | `git config --list --show-origin`; `man git-config` | https://git-scm.com/docs/git-config |
| Jujutsu | `home/.config/jj/config.toml` | `jj config list`; `jj config list --include-defaults` | https://docs.jj-vcs.dev/latest/config/ |
| Worktrunk | `home/.config/worktrunk/config.toml` | `wt config show` | https://worktrunk.dev/config/ |
| GitHub CLI | `home/.local/bin/gh` (account wrapper) | `gh config --help` (settings and defaults); `gh config list` | https://cli.github.com/manual/gh_config |
| OpenSSH | `home/.ssh/config`, `config.d/10-homelab.conf.tpl` | `ssh -G <host>` †; `man ssh_config` | https://man.openbsd.org/ssh_config |
| lefthook | `lefthook.yml` | `lefthook dump`; `lefthook validate` (run both in the checkout) | https://lefthook.dev/configuration/ |

The sandbox hides `~/.ssh`, so `ssh -G` inside the sandbox prints defaults, not this config.

## Secrets

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| 1Password CLI | `home/.config/op/`, every `*.tpl` under `home/` | `op --help`; `op inject --help` | https://www.1password.dev/cli/reference |

`op-render` and `op-adopt` are scripts in `home/.local/bin/`. The procedures are in
`secrets/README.md`.

## Agent tools

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| Claude Code | `home/.claude/`, the `core.claude-settings` resource in `dfm-module-core.toml` | `claude --help` | https://code.claude.com/docs/en/settings |
| Agent instructions | `home/.config/agents/AGENTS.md` | None | https://agents.md/ |
| MCP sync | `home/.config/mcp/` | `uv run --project mcp_sync sync-mcp-configs --help` (in the checkout) | `docs/ai-tools/mcp-setup.md` |
| Skills sync | `home/.config/skills/`, `dfm-module-skills.toml` | `uv run --project mcp_sync sync-skills --help` (in the checkout) | `mcp_sync/src/mcp_sync/skills.py` |
| pi | `home/.pi/agent/`, `home/.config/pi/web-search.json` | `pi --help` † | https://pi.dev/ |
| opencode | `home/.config/mcp/overrides/opencode.json` | `opencode debug config` † | https://opencode.ai/docs/config/ |
| hippo | `home/.config/hippo/` | `hippo --help`; `hippo config --help` | https://github.com/stevencarpenter/hippo |
| agent-journal | `home/.config/agent-journal/` | `agent-journal --help` | None public |
| agent-reap | `home/.config/agent-reap/config.toml` | `agent-reap --help` | `agent_reap/` in this repo |

The Claude Code settings schema is https://www.schemastore.org/claude-code-settings.json.

## Package and sync

| Tool | Config in this repo | Local command | Upstream docs |
| --- | --- | --- | --- |
| Homebrew | `Brewfile`, `Brewfile.personal` | `brew bundle --help`; `brew bundle list --file Brewfile --all` † | https://docs.brew.sh/Brew-Bundle-and-Brewfile |
| mise | `home/.config/mise/config.toml`, `conf.d/` | `mise settings ls --all`; `mise config ls` | https://mise.jdx.dev/configuration/settings.html |
| dfm | `dfm-bundle.toml`, `dfm-module-*.toml`, `dfm/profiles/` | `dfm --help`; `dfm status` † | https://github.com/stevencarpenter/dotfiles-manager |
| launchd | `home/Library/LaunchAgents/org.carpenter.maxfiles.plist` | `man launchd.plist`; `launchctl print gui/$(id -u)/org.carpenter.maxfiles` †; `launchctl limit maxfiles` | https://keith.github.io/xcode-man-pages/launchd.plist.5.html |
