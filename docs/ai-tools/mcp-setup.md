# MCP (Model Context Protocol) Setup Guide

## Overview

This dotfiles repo fans a layered MCP config out to every AI development tool automatically. The
fan-out is handled by the `mcp_sync/` Python tool, which `scripts/hooks-sync.sh` runs on every
`dfm sync` (through the `side-channels` updater). It skips a host that has no machine overlay.

## How It Works

Configs are merged in this order (later layers win), then transformed into each tool's format:

1. **Base templates**: `mcp_sync/src/mcp_sync/templates/<tool>.base.{json,toml}`: static per-tool
   scaffolding (only `codex` and `opencode` have one today).
2. **Master config**: `home/.config/mcp/mcp-master.json`: servers shared across *all* machine types.
   Currently **empty**: nothing is deployed everywhere (see below).
3. **Machine overlay**: `~/.config/mcp/machine/<identity>.json`: servers added for the host's
   identity (`scripts/host-capability.sh --identity`). The `personal` module links
   `home/.config/mcp/machine/personal.json`; an external bundle's identity module links its own
   (`docs/external-bundles.md`).
4. **Per-tool overrides**: each target reads `~/.config/mcp/overrides/<key>.json` at sync time to
   add/override servers for one tool. Wired in `sync.py`; no override files are managed in-repo yet
   (the deployed `~/.config/mcp/overrides/` dir exists but is empty).

The step is mcpSync in `scripts/hooks-sync.sh`; it reports a failure without failing the apply.

## Current MCP Servers

The master config is intentionally empty: no server is deployed to every machine. GitHub is no
longer an MCP server in this sync, and the `core.claude-settings` resource of
`dfm-module-core.toml` declares no Claude Code GitHub plugin. The retired `github` and `xcode` MCP server names are
scrubbed from generated targets and old in-place configs during sync. Railway was removed. All
remaining servers live in machine overlays:

| Server | Machine(s) | Package / command | Purpose |
|--------|-----------|-------------------|---------|
| **AWS CCAPI** | work | `uvx awslabs.ccapi-mcp-server --readonly` | AWS resource management (read-only) |
| **hippo** | personal | `uv run --no-sync --project ~/.local/share/hippo-brain hippo-mcp` | Local knowledge base / brain |
| **grafana** | personal, lab | `uvx mcp-grafana --disable-write` | Local Grafana (read-only). The master entry uses `localhost:3000`. The personal overlay sets `localhost:3030`, the hippo OTel stack. |
| **grafana-homelab** | personal | `uvx mcp-grafana --disable-write` | Homelab Grafana on i9 at `grafana.snugmarina.org`, tailnet only (read-only) |
| **grafana-cloud** | personal | `uvx mcp-grafana` | Grafana Cloud stack `daringdate906.grafana.net` (read and write, for dashboards) |
| **blender** | personal | `uvx --from git+https://projects.blender.org/lab/blender_mcp.git@<commit>#subdirectory=mcp blender-mcp` | Official Blender Lab server. It needs the Blender Lab `mcp` add-on running in Blender. The PyPI `blender-mcp` is a different, community project. |
| **blacksmith** | personal | `https://mcp.blacksmith.sh/mcp` (hosted, OAuth) | Official Blacksmith server: CI jobs, logs, tests, runner metrics, spend, and runner size recommendations. It covers only jobs that ran on Blacksmith runners. |
| **codegraph** | personal | `codegraph serve --mcp` | Local code-intelligence index |

## Sync Targets

The sync can write the merged config to these targets:

| Target name | Tool | Destination |
|-------------|------|-------------|
| `copilot-cli` | GitHub Copilot CLI | `~/.copilot/mcp-config.json` |
| `github-copilot` | GitHub Copilot (IDE) | `~/.config/github-copilot/mcp.json` |
| `github-copilot-intellij` | IntelliJ Copilot | `~/.config/github-copilot/intellij/mcp.json` |
| `cursor` | Cursor | `~/.cursor/mcp.json` |
| `vscode` | VS Code | `~/Library/Application Support/Code/User/mcp.json` |
| `junie` | Junie | `~/.junie/mcp/mcp.json` |
| `codex` | Codex CLI | `~/.codex/config.toml` (MCP servers patched in place; Codex owns the file) |
| `claude` | Claude Code | `~/.claude.json` (servers patched in place; tool-owned file) |
| `opencode` | OpenCode | `~/.config/opencode/opencode.json` |
| `xdg-mcp` | pi (`pi-mcp-adapter`) | `~/.config/mcp/mcp.json` |

### Turning a target off

The config says which targets a sync writes. No code change is necessary. Set the target name
to `false` in the `targets` object of `home/.config/mcp/mcp-master.json`:

```json
{
  "targets": {
    "cursor": false,
    "junie": false
  }
}
```

- A target with no entry is on.
- An identity overlay (`machine/<identity>.json`) can set the opposite value for its machines.
- A name that is not in the table stops the sync with exit status 1, before any write.
- For a target that is off, the sync writes nothing, `--check` compares nothing and `--capture`
  refuses. The sync does not delete a file that an earlier sync wrote.

The master config turns off the Copilot, Cursor and Junie targets, because those tools are not
in use.

## Adding a New MCP Server

Add it to the layer that matches its scope:

- **All machines** → `home/.config/mcp/mcp-master.json` (`servers` object).
- **One identity** → `home/.config/mcp/machine/personal.json`, or the external bundle's overlay.
- **One tool only** → `~/.config/mcp/overrides/<tool-key>.json` (e.g. `claude.json`, `cursor.json`).

The files are links into the checkout, so an edit takes effect at the next `just mcp-sync`.

A sync replaces each managed server entry whole and keeps entries that it does not manage
(`mcp_sync/src/mcp_sync/sync.py` `unmanaged (hand-added) ones are preserved`). A field edited by
hand in a managed entry does not survive the next sync, so put the change in one of the layers
above.

A server entry uses the standard MCP shape (`type`, `command`, `args`, `env`, …). The repo also
honours two sync-gate fields that are stripped before output: `enabled: true|false` (the canonical
convention) and `disabled: true|false` (foreign-schema compat): see `_is_server_enabled` in
`sync.py`.

## Manual Sync

```bash
uv run --project ~/.dotfiles/mcp_sync sync-mcp-configs
```

## Authentication / Credentials

- **AWS CCAPI**: reads `${AWS_PROFILE}` (expanded by the MCP client at launch); SSO config comes
  from the external `aws-config-gen` tool (owned by the work wrapper). No long-lived secret in the config.
- **hippo / grafana**: no credentials: local stdio servers talking to localhost.
- **grafana-homelab / grafana-cloud**: each reads a Grafana service account token
  from `${GRAFANA_HOMELAB_SA_TOKEN}` or `${GRAFANA_CLOUD_SA_TOKEN}`. The entry uses the
  `${VAR:-}` form, so an unset variable gives an empty token and the server returns 401.
  Only a client that expands `${VAR}` in `env` can use these two servers.
- **blacksmith**: OAuth sign-in in each client, once per client; no token in the config. Select
  **Read only** on the consent page. Write access can delete caches and start billed runs. Each
  connection covers one organization. Sign in with `/mcp` (Claude Code), `codex mcp login blacksmith`,
  `opencode mcp auth blacksmith`, or `/mcp-auth blacksmith` (pi).
- **GitHub** (the plugin, not an MCP server here): authenticates via the Claude Code plugin /
  `gh` keychain token, not via this sync.

Any secret-bearing env vars referenced by a server (`${VAR}`) come from the 1Password-rendered
`~/.config/zsh/.personal.env` (or the external bundle's own secret) and are sourced at shell startup.

## Troubleshooting

**Sync not running after apply?**
- Verify `uv` is installed: `which uv`
- Confirm the overlay exists: `ls ~/.config/mcp/machine/` lists `<identity>.json`
- Check the sync step: mcpSync in `scripts/hooks-sync.sh`

**Server not appearing in a tool?**
- Check for a per-tool override that excludes it: `ls ~/.config/mcp/overrides/`
- Confirm the server is `enabled` (or not `disabled`) in its layer
- Verify the tool's config was written: check the destination path from the table above

**Testing sync changes:**
```bash
uv run --project mcp_sync --group dev pytest mcp_sync/tests -v
```
