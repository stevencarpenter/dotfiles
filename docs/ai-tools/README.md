# AI Tools Configuration and Setup

This directory contains documentation for integrating AI-powered development tools into your workflow.

## Available Guides

### MCP (Model Context Protocol)
- **Documentation**: [MCP Setup Guide](./mcp-setup.md)
- Master MCP config synced to all AI tools via the `mcp_sync/` system

### Claude Code + Tmux

- Experimental agent teams are enabled, and teammates run inside the lead's pane.
- `dfm-module-core.toml` `teammateMode = "in-process"`: `auto` and `tmux` open a tmux split for each
  teammate, so the window size limits how many can start.
- `dfm-module-core.toml` `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` and
  `CLAUDE_CODE_WORKFLOW_MAX_CONCURRENT_AGENTS`: Claude Code counts Agent tool subagents and the
  agents of a workflow run separately, so both are raised. The workflow variable accepts 1 to 256
  and falls back to its default outside that range.
- `dfm-module-core.toml` `cleanupPeriodDays`: Claude Code deletes transcripts older than this and
  has no unlimited value (it rejects `0`), so the setting is 100 years. Transcripts started in
  Claude Desktop have their own key, `desktopSessionCleanupPeriodDays`, whose default is no limit.
- Tmux status bar shows Claude state with everforest stoplight colors (green=working, yellow=waiting)
- `home/.config/tmux/scripts/claude-pane-monitor.sh` runs every status interval and sets
  `@claude_state` on each window. A pane title that starts with a braille spinner is green
  (`#a7c080`, working). One that starts with ✳ is yellow (`#dbbc7f`, waiting). Other titles, such as
  `nvim`, are not treated as Claude panes. The everforest palette is defined inline, with no theme plugin.
- Window names show `#{pane_title}` through `automatic-rename-format`, so a tab shows the Claude
  session name.
- [Tmux runtime lifecycle](./tmux-runtime-lifecycle.md): cwd inheritance, explicit tmux startup,
  socket/pane/process leaks, stateful plugin residue, and source-to-live verification

### Hippo

- [Hippo usage measurement](./hippo-usage-measurement.md): the 2026-08-23 baseline for
  `mcp__hippo__*` recall checks, the 2026-08-30 and 2026-09-23 re-measure commands, and the
  `tool_calls_json` constraints that keep runs comparable
- [Hippo model experiment](./hippo-model-experiment.md): record real enrichment requests, then
  run an unattended model, quantization, temperature and thinking comparison
  (`just hippo-experiment`) and decide from its report and blind sample
- [Hippo effectiveness study](./hippo-effectiveness-study.md): a phased plan to measure whether
  the 4-bit enrichment model is materially worse than 8-bit, starting with a read-only
  `hippo.db` probe (`just hippo-study-probe`)

### Claude Code statusline and hooks

- `home/.claude/statusline-command.sh` `status --porcelain`: The statusline counts changed files
  on each tick. This replaced a Stop hook that ran pre-commit, which was too slow and ran in every
  directory. The count costs one git call per tick, about 5 to 15 ms (recorded 2026-07-17).
- `home/.claude/statusline-command.sh` `38;2;`: The colors are explicit RGB, because Ghostty and
  tmux map ANSI bright-black secondary text to a color that is too dim. The colors use `$'...'`
  strings and the final `printf` uses `%s`, not `%b`, so a literal `\t` in a path or a branch
  name is not expanded. Change the two together.
- `home/.claude/hooks/wt-create.sh` `--format=json`: `wt switch --format=json` prints
  `{"action":"created","branch":"...","path":"...","created_branch":true,"base_branch":"main"}`
  (verified 2026-05-08), and the hook prints `.path`. The fallback suffix is a timestamp, the
  PID and a random tag. The PID separates concurrent runs, and the tag covers PID reuse.

### pi

- `home/.pi/agent/extensions/omlx-discovery.ts` `GUESSED_MODEL_DEFAULTS`:
  `home/.pi/agent/models.personal.json` declares the oMLX provider with no models, so a model removed
  in the oMLX console does not stay listed. The extension registers the models that the oMLX server
  serves, so pi lists none when the server is down at startup. The guessed metadata can be wrong. Pin a
  per-model override in `models.personal.json` when a model misbehaves.
- `home/.pi/agent/extensions/subagent/config.json` `cleanupDays`, `retainTerminal`: Pi never expires
  its own sessions, but `pi-subagents` deletes subagent transcripts and forked session copies after
  a week, and old mission records past a count. `0` turns off the first. The second has no
  unlimited value, so it is set far above any real count. The package also expires async run state
  and chain directories in the temp directory, and has no setting for that.

### Codex

- `~/.codex/config.toml` has no retention setting, on purpose. Session rollouts have no expiry, and
  `history.jsonl` is trimmed only when `history.max_bytes` is set. Codex also trims its diagnostic
  logs (`logs_2.sqlite` and `log/tui/`) by age and size, with limits that are compiled in.

## Environment Variables

Personal API keys and tokens live in `~/.config/zsh/.personal.env`, rendered from 1Password
references by `op-render`. See the main [README](../../README.md) for the split personal/work secret
workflow.
