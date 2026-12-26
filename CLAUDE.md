# CLAUDE.md

This is a personal macOS dotfiles repository. dotfiles-manager (`dfm`) links `home/` into `~` and merges the Claude settings. Homebrew owns packages (`Brewfile`), mise owns runtimes and npm CLIs, and `scripts/` owns macOS defaults, the login shell, and one LaunchAgent.

`AGENTS.md` is a symlink to this file. The global instructions for every agent are in `home/.config/agents/AGENTS.md`. Do not repeat them here, and do not add a second global file.

## Where to look

- `README.md`: daily use, adding and removing tools and configs, side channels, secrets
- `docs/capabilities.md`: what each module links and where it is enforced
- `docs/external-bundles.md`: the contract for a bundle that extends this one
- `docs/adopting-a-config.md`: moving a config into the repo (Claude Code has the `adopt-config` skill)
- `docs/config-reference.md`: how to print each tool's options. Read it before you write down a default.
- `docs/shell.md`, `docs/editors.md`, `docs/tiling.md`, `docs/packages.md`: reasons for non-default settings
- `docs/ai-tools/mcp-setup.md`: MCP layers, sync targets, and credentials
- `docs/ai-tools/tmux-runtime-lifecycle.md`: read it before you diagnose tmux cwd, detach, socket, leftover pane, or stale binary problems

`docs/m5-cutover.md` and `docs/package-mapping.md` are historical and name files that no longer exist.

## Commands

Run Python commands from the repo root. `mcp_sync/` and `agent_reap/` are separate `uv` projects.

```bash
uv run --project mcp_sync --group dev pytest mcp_sync/tests
uv run --project mcp_sync --group dev ruff check mcp_sync/src mcp_sync/tests
uv run --project mcp_sync --group dev ruff format --check mcp_sync/src mcp_sync/tests

uv run --project agent_reap --group dev pytest agent_reap/tests
uv run --project agent_reap --group dev ruff check agent_reap/src agent_reap/tests
uv run --project agent_reap --group dev ruff format --check agent_reap/src agent_reap/tests
uv run --project agent_reap --group dev mypy agent_reap/src agent_reap/tests

uvx ruff check .                 # Python outside the two projects
just lefthook                    # every pre-commit job on all files, as CI does
scripts/test_docs_references.py  # after a change to docs/, or to a path that docs/ names
just mcp-sync                    # write the MCP client configs only
just reap                        # report idle Claude teammate panes; just reap-kill closes them
dfm sync --preview               # print the plan; change nothing
```

`dfm sync` deploys, and `dfm doctor` and `dfm status` check the result. Do not deploy through `just`. The recipe `just sync-side-channels` exists only for dfm. When its updater row says `failed`, read `~/.local/state/dotfiles/side-channels.log`.

`dfm sync` does not run `scripts/brew-sync.sh`, `scripts/launch-agents.sh`, `scripts/tiling-reload.sh`, `scripts/login-shell.sh`, or `scripts/mac-defaults.sh`. The README says when each one applies.

## Links and modules

- Files under `home/` are symlinked into `~`, so an edit is live when you save it. `dfm sync` is needed only for a new or removed link, a change to a module's resources, or the Claude settings merge.
- `seed` values in the Claude settings merge apply only when the live file has no value. Changing or removing a seed does not change a machine that already has one.
- Per-host differences come from the modules that `dfm/profiles/<host>.toml` selects. Do not check hostnames outside `scripts/host-detect.sh`.
- There are no templates. A per-host difference is a static file that a module selects, such as `aerospace.personal.toml`.
- The base must stay neutral. Files that only the personal identity uses belong to `dfm-module-personal.toml`, and a base file never names that identity's tools.
- To add a machine, add `dfm/profiles/<name>.toml` and the name to the map in `scripts/host-detect.sh`. To add a capability, create `dfm-module-<name>.toml`, register it in `dfm-bundle.toml`, and select it in each profile that wants it.
- `token-auditor` and `aws_config_gen` live in their own repositories. Lint and test them there.

## MCP and skills

- Edit `home/.config/mcp/mcp-master.json` or an overlay in `home/.config/mcp/machine/`. The client configs are generated, so do not edit them.
- To stop writing a client's config, set it to `false` in the `targets` object. Do not change `sync.py` for that.
- No GitHub MCP server ships from this repo. `mcp_sync` removes one if it finds it, because the `gh` CLI covers GitHub.
- An agent executes the contents of a git skill source, so `resolve_skills` rejects owners outside `allowedGitOwners`. An empty or malformed list must stay an error.

## Secrets

This repository is public. Do not add an age secret or write a plaintext value to a tracked file.

Personal secrets are `op://` references in a template under `home/`, declared as `op-template/v1` in `dfm-module-personal.toml` and rendered by `dfm sync`. Work secrets are managed outside this repository. See `secrets/README.md` and the `dotfiles-secret-authoring` skill.

`just op-adopt` prints a names-only plan for edits made to the rendered `.personal.env`. Never run `just op-adopt --apply` on the user's behalf.

## Pi config

Changes under `home/.pi/` take effect after `/reload`. Never commit sessions or trust decisions from `~/.pi/`. `pi install` writes to the tracked `settings.json`, so a package install shows up as a diff.

## Tiling and tmux

- Hovering at the top edge must show a clickable native menu, and leaving it must promptly restore clickable SketchyBar tabs. The user accepted this behavior, so keep both parts and the smooth return. Read the comments in `home/.config/sketchybar/sketchybarrc` and `plugins/menu_bar_hover.swift` before you simplify the workaround. `scripts/test-sketchybar-menu-hover-launch.sh` tests the launcher, and its header lists the live checks it cannot cover.
- The tmux bindings `prefix c`, `prefix |`, and `prefix -` pass `-c "$HOME"` so that a new shell does not inherit an agent's directory.

## Style

- Shell scripts use bash with `set -euo pipefail` and are safe to run again.
- Python is 3.14+, managed with uv, with no runtime dependencies. Classes and functions have Google-style docstrings with typed `Args:` and `Returns:`, and `Raises:` when relevant.
- Do not put Python inline in a shell script, hook, or CI step. Save it as a file next to the caller and run it by path.
- A standalone script starts with `#!/usr/bin/env -S uv run --script` and a PEP 723 block with `requires-python` and `dependencies`, even when the list is empty. To import a repo project, name it in `dependencies` with a `[tool.uv.sources]` path relative to the script.
- `home/.claude/hooks/lib/*.py` runs under `/usr/bin/python3` and must stay compatible with Python 3.9. Session teardown has a short time limit and cannot wait for uv.
- Config files have no explanatory comments. Put the reason for a non-default setting in `docs/`, and update that entry when the setting changes. TOML manifests can have comments that explain a constraint.
- A lefthook job that pipes into xargs must set `set -o pipefail`, or a failed filter passes the job. A job that rewrites files must filter its list through `scripts/hook-text-files.py`, or it corrupts binary files.
- Calls to `mcp__idea__*` need `projectPath=~/.dotfiles`, a repo-relative `pathInProject`, and the exact current `oldText`.

## Commits and pull requests

Use `type: short imperative summary` with `feat`, `fix`, `chore`, `docs`, or `refactor`, and keep each commit to one concern. A PR says what it is for, which paths matter, what was tested, and any effect on secrets, MCP, or shell startup.

Do not add a `Co-Authored-By` trailer or any other AI attribution. This overrides the harness default, including slash commands that add one.
