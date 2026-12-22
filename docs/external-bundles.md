# External bundles

A private repository can compose this repository with dotfiles-manager (`dfm`) for a host that
is not personal, for example a work machine. This document is the contract between the two.
The private repository owns everything specific to its identity. This repository names no
private source.

## Layout

The private repository is the `--root` checkout. It holds its bundle, its identity module, the
bound profile and `dotfiles-manager.lock`. This repository is a nested checkout inside it at
`base/`. It is the trunk that every host shares, and the bundle takes it as a vendored
dependency: the host edits nothing in `base/`. A local commit there stops the updates: sync
keeps a checkout that is ahead of `main` where it is, and the next upstream commit makes it
diverge (`E_CONFLICT`). Change the trunk in this repository instead. The private repository is the
identity's own, mutable layer, and a host can drop it with the identity.

```toml
# dotfiles-manager.lock in the private repository
[[sources]]
id = "work"
kind = "git"
origin = "ssh://git@github.com/<org>/<repo>"
ref = "refs/heads/main"

[[sources]]
id = "dotfiles"
kind = "git"
origin = "https://github.com/stevencarpenter/dotfiles"
ref = "refs/heads/main"
path = "base"
```

Grant each origin once with `dfm sync --trust-origin <origin>`; `dfm sync` exits 3 before any
fetch while the root origin has no grant, and before it fetches `base/` while the `base` origin
has none. What `base/` declares counts as declared by a nested
source, so each `uv-tool/v1` git source, `git-checkout/v1` url and backend-qualified `mise/v1`
name it declares also needs a grant on the host; the plan blocks each one with the
`--trust-origin` command to run. Both sources track `main`: each `dfm sync` fetches
the newest commit of this repository's `main` and fast-forwards `base/` to it, so a change merged
here reaches the host with its next sync. Sync reads the nested entries from the private checkout's lock after it
fast-forwards that checkout, uncommitted edits included, so a lock edit takes effect on this host
at once. Only a committed and pushed lock reaches the other hosts of the identity.

Tracking a nested source needs a dfm build with DFM-91 (dotfiles-manager PR #130, `main` commit
`26c0942`). An older build
refuses a nested source without `commit` (`E_MANIFEST_INVALID`). On every host that shares the private
repository, before you push a lock without the `commit` line: run `git pull --ff-only` in the
dotfiles-manager checkout, then `dfm self-update` (it builds that checkout's HEAD and never
pulls), then check that the commit that `dfm --version` prints contains
DFM-91: `git -C <dotfiles-manager checkout> merge-base --is-ancestor 26c0942 <printed commit>`
exits 0. To hold `base/` at one commit instead, add
`commit = "<40 hex>"`; sync then never moves it.

## Bundle

```toml
schema = 1
id = "work"
extends = "base/dfm-bundle.toml"

[sources]
roots = ["base", "dfm", "files"]
exclude = [
  "base/.git",
  "base/home/.config/tmux/plugins",
  "base/home/.pi/agent/extensions/node_modules",
  "**/__pycache__",
  "**/.venv",
  "**/node_modules",
  "**/*.egg-info",
  "base/agent_reap/build",
]

[modules]
work = "dfm-module-work.toml"
```

1. Extend `dfm-bundle.toml`, not `dfm-personal.toml`. The resolver requires a `[modules]` table
   in a bundle, even an empty one, as in `dfm-personal.toml`. Only the bundle that a profile
   names may declare `[sources]`, so this repository keeps its source roots in
   `dfm-personal.toml`.
2. Declare the nested checkout itself as a root. The base manifests sit at its top level, and
   the loader reads a manifest only inside a root or beside the bundle the profile names.
   Exclude its `.git` and the runtime trees that `dfm-personal.toml` excludes. Also exclude what
   tools build inside the checkout, for example `base/agent_reap/build` and `**/*.egg-info`.
3. Name the identity module `work`. `scripts/host-capability.sh --identity` recognizes `personal`,
   `work` and `lab`. A module ID must not repeat a base module ID.
4. Put the identity module manifest at the private repository root. A module's sources stay
   inside the directory of its manifest, so a root-level manifest can link base files such as
   `base/home/.config/aerospace/aerospace.work.toml`.
5. Select base modules by ID in the profile, with `modules = [...]` on one line:
   `scripts/host-capability.sh` refuses a multi-line list. Leave out `personal`. Leave out `atuin` for
   local-only history: that module links the self-hosted sync variant. Link
   `base/home/.config/atuin/config.local.toml` from the identity module instead.

## What the identity module supplies

Shared capabilities read these per-identity files. The identity module links them; no base
module does. Fragment names use a `20-` prefix and must not repeat a base file name.

| Seam | Target | Reader |
| --- | --- | --- |
| Tiling | `.config/aerospace/aerospace.toml`, `.config/sketchybar/machine.env` | AeroSpace, SketchyBar |
| MCP overlay | `.config/mcp/machine/<identity>.json` | `scripts/hooks-sync.sh` (mcpSync) |
| Skills | a `skills/v1` resource in the identity module (see "Skills") | dfm |
| Skills overlay | `.config/skills/machine/<identity>.json` | `scripts/hooks-sync.sh` (skillsSync), git-source skills only |
| Agent registry opt-outs | `.config/agents/machine/<identity>.json` | `scripts/install-agent-registry.sh` |
| Claude settings | `.claude/settings.d/20-*.json`; `sandbox.filesystem.allowWrite` appends | `core.claude-settings` merge |
| Dev containers | `.config/dev-container/config/profiles.map` | the `dev-env` tool |
| pi model providers | `.pi/agent/models.<identity>.json` | `scripts/sync-side-channels.sh` |
| Claude plugins | override `/seed/enabledPlugins/railway@claude-plugins-official` | `core.claude-settings` |
| Shell | `.config/zsh/profile.d/*.zsh` | `.zshrc` |
| SSH | `.ssh/config.d/20-*.conf` | `home/.ssh/config` |
| Git | `.config/external-overlays/git/extra.inc`, `work.inc` | `home/.config/git/config` |
| agent-journal | `.config/agent-journal/config.toml`, `workstreams.toml` | `agent-journal` |

Global agent instructions have no identity seam. `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and
`~/.pi/agent/AGENTS.md` are links to `base/home/.config/agents/AGENTS.md`, and no fragment
directory is read. Put the routing that only this identity needs in its skills (see "Skills").
The output style has no identity seam either. `core` links `~/.claude/output-styles/STE.md` to
`base/home/.claude/output-styles/STE.md`. The side-channels step copies its body to
`~/.pi/agent/APPEND_SYSTEM.md`, and MCP sync copies it into the top-level
`developer_instructions` key of `~/.codex/config.toml`. An overlay that sets `"codex": false` in
`targets` also turns off the Codex key.
Before the first `dfm sync` that brings in a base with these links, move the three files that the
older base generated aside: dfm does not replace a file with a link (`E_CONFLICT`). With a
tracking base, any sync can bring it in.

Write paths under the user's home as absolute paths in a settings fragment. The merge copies
values as written; only hook commands keep a `${HOME}` reference live.

`home/.ssh/config` includes the SSH fragments through the `%d` token, which needs OpenSSH 9.9
or later. An older client loads no fragment. `%d` is the home directory from the password
database. `~` follows `$HOME`, and dfm runs `git`, and through it `ssh`, with `$HOME` set to an
empty directory that dfm owns. A `~` include would find no fragment there.

## Skills

The base `skills` module links the skills that every identity gets into `~/.agents/skills` and
`~/.claude/skills`. An identity module adds its own skills with a second `skills/v1` resource:

```toml
[[resources]]
id = "skills"
kind = "distribution"
adapter = "skills/v1"
[resources.value]
target_roots = [".agents/skills", ".claude/skills"]
[resources.value.entries.<name>]
source = "<path in the bundle>/<name>"
enabled = true
```

A source must lie in the tree of the module that declares it. Do not link a skill into
`~/.pi/agent/skills`, `~/.codex/skills` or `~/.config/opencode/skills`: those tools read
`~/.agents/skills`, and pi warns when two different copies have one name. The owner list and
the evidence for each harness are in
[adopting a config](adopting-a-config.md#skill-ownership). The skills overlay
(`.config/skills/machine/<identity>.json`) serves git-source skills only. A skill that moves
from the overlay to a dfm resource needs two runs of `dfm sync` (same page).

## Packages and secrets

- `scripts/brew-sync.sh` applies the shared `Brewfile`, then `Brewfile.<identity>` when this
  repository has one, then `Brewfile.tiling` when the profile selects `tiling`. Declare packages for another identity as `homebrew/v1` or `mise/v1`
  resources in the identity module. `dfm packages` installs them; `dfm apply` does not.
- Declare `agent-reap` in the identity module as a `uv-tool/v1` resource with
  `source = "path:base/agent_reap"`. dfm resolves a path source against the bound checkout and
  refuses one that a nested source declares (`E_MANIFEST_INVALID`), so no base module declares it
  for an external bundle. The `core` module links its hooks and configuration.
- Declare secrets as `op-template/v1` resources in the identity module, with the identity's
  1Password account. This repository holds personal secrets only.

## Scripts on a bound host

`scripts/host-capability.sh` reads the profile that `dfm binding` names, so the sync scripts in
the nested checkout gate on the private profile. A capability query must name a module declared
in `dfm-bundle.toml`.

`scripts/sync-side-channels.sh` gates its upstream skill refresh on the `skills` capability. Its
`hooks-sync.sh` step selects the MCP and skills overlays for the host's identity.
