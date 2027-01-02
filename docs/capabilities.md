# Capabilities

A capability is a module, and a host has it when its profile selects that module. This page lists
the files that enforce each one. The table of which host has what is in the
[README](../README.md#machines-and-capability-gating).

`scripts/host-capability.sh <cap>` prints 1 or 0 from the profile that `dfm binding` names, or from
`dfm/profiles/<host>.toml` before the machine is bound. `--identity` prints the identity module. The
gates in `scripts/sync-side-channels.sh` read it, and `scripts/test-host-capability.sh` pins the
personal-mac answers.

- **`tiling`**: `dfm-module-tiling.toml` (shared sketchybar/borders links; the identity module
  links `aerospace.toml`, `machine.env` and `layouts`) and
  `scripts/tiling-reload.sh`. The WM taps, formulae, the AeroSpace cask and
  `font-sketchybar-app-font` are in `Brewfile.tiling`, which `scripts/brew-sync.sh` applies only
  when the profile selects `tiling`. `personal-mac` does not select it; an external bundle can.
- **`omniwm`**: `dfm-module-omniwm.toml` declares only the `omniwm` cask as a `homebrew/v1` package,
  so `dfm sync` installs it on any host that selects the module. The identity module links all
  OmniWM configuration (`init.luau`, `settings.luau` and `shell/` in `personal`), so one identity's
  layout never reaches another host. `Brewfile.personal` keeps the `cask` line for `bootstrap.sh`
  and `just brew-audit`, which read only the Brewfiles. OmniWM uses its own bar and borders, so a
  host must not select both `omniwm` and `tiling`.
- **`atuin`**: `dfm-module-atuin.toml` links `~/.config/atuin/config.toml` to `config.sync.toml`
  (self-hosted `sync_address`). A host without the module gets no managed atuin config;
  `config.local.toml` (`auto_sync = false`) is the variant for such a host; an external bundle's
  identity module links it. Both include `history_filter` and `[tmux] enabled`.
  `scripts/check-atuin-parity.py` keeps the two filter lists identical.
- **`mcp`**: `dfm-module-mcp.toml` (master config + pi links + mise `conf.d/axi.toml`; the
  identity module links the `machine/<identity>.json` overlay) and the
  `mcpSync` step of `scripts/hooks-sync.sh`. (No github MCP server ships anywhere: `mcp_sync`
  strips a `github` server via `RETIRED_MCP_SERVER_NAMES`, and the `github@claude-plugins-official`
  plugin, which bundles a remote GitHub MCP server, is not declared in the
  `core.claude-settings` resource of `dfm-module-core.toml`. The `gh` CLI is used for GitHub instead.)
- **`skills`**: `dfm-module-skills.toml` declares the shared skill store. Its `skills/v1`
  resource links each entry into `~/.agents/skills` (Codex, pi and opencode read it) and into
  `~/.claude/skills` (the only skill directory Claude Code reads). The identity module declares
  its own entries the same way. A skill name has one owner
  (`docs/adopting-a-config.md`, "Skill ownership"). The `skillsSync` step of
  `scripts/hooks-sync.sh` delivers git-source skills only; the module links its manifest and the
  identity module links the overlay.
  **Git-source provenance is enforced in code**, not just by review: a git skill source is a
  tracking clone (`fetch` + `reset --hard FETCH_HEAD`) whose contents an agent then executes, so
  `resolve_skills` rejects any source whose `<host>/<owner>` is not in an allowlist
  (`DEFAULT_ALLOWED_GIT_OWNERS` in `mcp_sync/src/mcp_sync/skills.py`). An empty or
  malformed `allowedGitOwners` is an error, never allow-all. This repo's default names only the
  maintainer's own forge account; a machine overlay extends the list via `allowedGitOwners` (it
  deep-merges into the manifest). A private overlay can permit its own organization without adding
  that organization's name to this public repository.
- **`gui`**: no resources. GUI casks and display fonts live in the `Brewfile`.
- **`dev`**: `dfm-module-dev.toml` (mise `conf.d/dev.toml`). The dev-only LSP plugins are the
  personal-mac variant of the Claude settings merge in `dfm-module-core.toml`.
- **`infra`**: `dfm-module-infra.toml` (mise `conf.d/infra.toml`).
- **`agent_journal`**: `dfm-module-agent-journal.toml` links the CLI wrappers; the identity
  module links `config.toml` and `workstreams.toml`.
- **`agents`**: contributes the `emit-routing-context.sh` SessionStart handler to the Claude
  settings merge. The personal registry clone, install and validation run in
  `scripts/sync-side-channels.sh`, gated by `scripts/host-capability.sh agents`. The registry
  (`stevencarpenter/agents`) is public, and a work host that selects `agents` installs it too.
  The registry's `blind-review` skill is not part of that install: the personal skills overlay
  deploys it from the `agents` git source (`main`), so a change reaches hosts after it merges.
- **`personal`** (identity): `dfm-module-personal.toml` links the personal shell profiles,
  hippo, homelab-over-Tailscale SSH fragment template, and contributes the
  hippo SessionStart handler. It merges the hippo hook into `~/.codex/hooks.json` (`codex-hooks/v1`)
  and declares the `omlx-app/v1` service. The oMLX console owns `~/.omlx/model_settings.json`. Do not
  declare model settings here: removing a declared model in the console makes `dfm sync` fail with
  `E_CONFLICT`. It also links the identity files of shared capabilities: the
  Claude `settings.d` `allowWrite` and OmniWM write-guard fragment, the MCP and skills overlays, the pinned skills,
  the OmniWM configuration and the journal config. It owns everything for local
  models and personal services: the opencode provider override (with `"discover": true` for live
  oMLX models), pi's `models.personal.json` and `omlx-discovery.ts`, the dev-container `profiles.personal.map`, and the
  override that turns the Railway Claude plugin on. `Brewfile.personal` holds railway
  and the personal Rust tools. The base must stay neutral: a base file never names this identity's tools.

`token-auditor` is not gated. The `core` module installs it on every machine.

There is no `wireguard` module, because the home network uses Tailscale (`docs/networking.md`). A
device that needs a raw WireGuard tunnel needs a new module and a consumer that reads it.
