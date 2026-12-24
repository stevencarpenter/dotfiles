# Adopting a tool's config into the dotfiles

You install a tool, test-drive it for a while, and decide to keep it. This is the
procedure for promoting its ad-hoc config (and the tool itself) into managed dotfiles so
it reproduces on every machine.

This repo uses **checkout symlinks**: the deployed file points to the
repo file (`~/.config/foo` → `~/.dotfiles/home/.config/foo`). Edits need no apply.
An existing real file at the target path blocks the plan (`E_CONFLICT`); you move it aside
before planning.

## When an apply is required

- **Raw config content:** editing an *already-linked* file under `home/` needs no apply.
- **Adding a new file/path:** the manager must create the symlink. Needs `dfm sync`.
- **Packages:** a `Brewfile` edit takes effect at the next `scripts/brew-sync.sh` run, which
  you run by hand; `dfm sync` does not run it. A mise edit takes effect at the next
  `mise install` or `dfm sync` (its `mise` updater).

**Adoption requires an apply** because it adds a new `[[resources]]` link.
Subsequent edits to the linked file need no apply.

## Collision handling

The planner refuses a real file or directory at a managed target: the plan shows the path as
`blocked … E_CONFLICT`, `dfm sync` stops there, and no flag overrides it. Before you plan,
verify the repository copy, then move the original aside
(`mv ~/.config/foo/config ~/.config/foo/config.pre-dfm`). Keep that backup until the apply and
the tool both check out, then delete it.

`--allow-adopt <operation-id>` covers two cases. In both, `dfm sync` withholds the operation and
prints the flag to add. For a
link resource: the live path already is the exact symlink the plan would create (made by stow
or by hand) and the manager does not own it yet; the plan shows it as `adopt`. For the
`claude-settings/v1` merge: the first write into an existing `~/.claude/settings.json` that
the manager does not own yet (`takeover`). Neither case covers a real file at a link target.

## Procedure

1. **Declare installation and update ownership.** A fresh machine must be able to install
   the tool through the owning package manager or an idempotent setup command.
   - Formula, cask or font → `Brewfile`.
   - Version-managed CLI → the appropriate `home/.config/mise/conf.d/` fragment.
   - Application-owned updates → the [provisioning contract](#update-ownership) below.

2. **Move the tuned config into the repo.** Copy `~/.config/foo/config` →
   `~/.dotfiles/home/.config/foo/config`, preserving exactly what you tuned. The `home/`
   tree mirrors `~`, so the relative path is identical.

3. **Choose file-level vs directory-level linking.**
   See [Decision: file vs directory](#decision-file-vs-directory-linking) below.

4. **Declare the link in a module manifest.** Add a `[[resources]]` stanza to:
   - all machines → `dfm-module-core.toml`
   - personal-only → `dfm-module-personal.toml`
   - capability-gated → the matching `dfm-module-<cap>.toml`
   - needs a new capability → **[add a module](#adding-a-module)**.

   ```toml
   [[resources]]
   id = "config-foo-config"
   kind = "link"
   adapter = "fs-link/v1"
   target = ".config/foo/config"
   [resources.value]
   source = "home/.config/foo/config"
   ```

   A directory link adds `directory = true` under `[resources.value]`.

5. **Move the original aside.** Verify the repository copy, then
   `mv ~/.config/foo/config ~/.config/foo/config.pre-dfm`. A real file at the target blocks
   the plan with `E_CONFLICT`; see [Collision handling](#collision-handling).

6. **Plan.** `dfm sync --preview`. The plan shows the new link as `planned`.

7. **Apply.** `dfm sync`. The manager creates the symlink.

8. **Verify.** `realpath ~/.config/foo/config` lands in `~/.dotfiles/…` and the tool still
   reads it. Then delete the `.pre-dfm` backup.

A helper plans the file copy, link, and collision handling:

```bash
bash .claude/skills/adopt-config/scripts/plan_adoption.sh ~/.config/foo/config
```

It prints the repo target path, a file-vs-directory recommendation (by scanning for tool
state), a collision check, and the exact stanza to add. It does **not** decide the
module or the package source: those are judgment calls it surfaces for you.

## Update ownership

Each component has one update owner. Choose it from the application's supported lifecycle, not
its release frequency alone. A version manager can handle frequent CLI releases; an application
coordinating persistent workers may need its own update and restart protocol. Application-owned
installations are provisioned from `scripts/sync-side-channels.sh`, gated by the same capability
as their configuration, and link only individual declarative settings; the application keeps
its own versions, runtime state, and update receipts.

For rapidly changing upstream skills, prefer the maintainer's supported installer and a
shared `~/.agents/skills` installation. Keep locally authored skills and deliberately patched
forks in the skills module or the identity module, with no overlapping ownership of a skill path.

`gh-axi` follows its [upstream installation instructions](https://github.com/kunchenguid/gh-axi):
the side channels run `DISABLE_TELEMETRY=1 mise exec -- npx --yes skills@latest add
https://github.com/kunchenguid/gh-axi/tree/main/skills/gh-axi --skill gh-axi --global --yes
--agent claude-code codex`. The installer owns the shared content, the Claude Code link and its
lock record. The installer writes the lock record to `$XDG_STATE_HOME/skills/.skill-lock.json`
(`~/.local/state/skills/.skill-lock.json` on this host), or to `~/.agents/.skill-lock.json` when
`XDG_STATE_HOME` is unset. dfm clears the environment of the side channels, so
`scripts/sync-side-channels.sh` sets `XDG_STATE_HOME` for the installer, and the installer
writes the same record as an interactive shell. The `--agent` list must name one agent that reads
`~/.agents/skills` (`codex`). With `claude-code` alone, the installer copies the skill into
`~/.claude/skills` and writes nothing to the shared store (checked with `skills@latest` on
2026-12-01). dfm's `skills` updater runs `mise exec -- npx skills@latest update`, which keeps the installed
skills at their newest version. Neither the installer version nor the skill revision is pinned.
Mise manages the global CLI installation; upstream's skill can also invoke unpinned `npx`, which
does not inherit mise's release-age constraint.
Running agents may retain previously loaded skill instructions until they reload or restart.

### Skill ownership

Every harness reads its skills from one store, and each skill name has one owner.

- `~/.agents/skills/<name>` holds the skill: a directory, or a link to its source. Codex, pi and
  opencode read this directory.
- `~/.claude/skills/<name>` exists for Claude Code only, which does not read the shared store. It
  is a link, so the content exists once.
- The tool directories (`~/.pi/agent/skills`, `~/.codex/skills`, `~/.config/opencode/skills`)
  get no managed skill. Content that a tool puts there itself (for example
  `~/.codex/skills/.system`) is not managed.
- Junie, Copilot and Cursor are not in use, so dfm links nothing into their directories.

| Owner | Skills | Record |
| --- | --- | --- |
| dfm `skills/v1` resource | locally authored skills: `skills.shared` for every identity, `<identity>.skills` for one identity | the dfm ledger |
| dfm link resource | `use-railway` (shared store and Claude Code link) | the dfm ledger |
| `skills` installer | upstream skills such as `gh-axi` | `$XDG_STATE_HOME/skills/.skill-lock.json` |
| `sync-skills` | git-source skills only (`blind-review`) | `~/.local/state/mcp-sync/skills-state.json` |
| a vendor installer | skills that a tool installs for itself | none |

dfm refuses two resources that claim one path, and it never replaces a directory or a link that
it does not own. It cannot see the other owners, so do not declare a name that another owner
holds.

To add a locally authored skill, put it in `skills/personal/<name>` and add an entry to the
`skills/v1` resource of the skills module or of the identity module. `dfm sync` creates both
links.

dfm does not adopt an existing link to a directory. When a skill moves from `sync-skills` to a
dfm resource, remove it from the `sync-skills` manifest in the same change. The first `dfm sync`
creates the shared-store link, and `sync-skills` then removes its own links. The second
`dfm sync` creates the Claude Code link.

The user directories that each harness reads, checked on 2026-12-01 on the personal Mac unless
the row says otherwise:

| Harness | Reads `~/.agents/skills` | Also reads | Evidence |
| --- | --- | --- | --- |
| Codex CLI 0.172.0 | yes | `~/.codex/skills` | `codex debug prompt-input` listed a skill that existed only in the shared store. It lists a name that is in both directories once. |
| pi 1.7.0 | yes | `~/.pi/agent/skills`, read first | `dist/core/package-manager.js` and `dist/core/skills.js`. A second path to the same real file is skipped. Two different files with one name give a collision warning. |
| opencode 2.4.3 | yes, from the binary only | `~/.claude/skills`, `~/.config/opencode/skills` | The local binary names `~/.agents` and `~/.claude` as skill sources. No live skill listing was obtained. |
| Claude Code | no | `~/.claude/skills` only; it follows directory links | <https://code.claude.com/docs/en/skills>, read on the work machine on 2026-11-30 |

Dependency ownership is separate: an application owns its code and lifecycle, while mise owns its
companion CLI installations. Installing a dependency does not prove a running process uses it;
retain old mise installations with `upgrade --no-prune`.

## Decision: file vs directory linking

The question: **does the tool write runtime state into the same directory as its config?**

- **File-level** (link `.config/foo/config`): the safe default. Use whenever the tool also
  writes caches, history, logs, sockets, lockfiles, or `.git` state alongside its config.
  You manage only the config; runtime state stays out of the repo checkout.
- **Directory-level** (link `.config/foo`, `directory = true`): only when the *entire*
  directory is config you author and the tool does not write state there. Sibling config
  files are linked automatically. If the tool writes state into a directory-linked path, it
  flows through the symlink into the **repo working tree** and dirties git.

This repo's own precedents (all in `dfm-module-core.toml`):

| Config | Linked as | Why |
|---|---|---|
| `nushell/config.nu` | file | nushell writes `history`/`env.nu` in the dir |
| `git` | directory | pure config dir (+ `.gitignore_global`); no state written |
| `nvim` | directory | LazyVim rewrites `lazy-lock.json` in place: expected & wanted in-repo |

When unsure, link the file. You can always widen to a directory later.

## Cross-agent note

The auto-triggering skill (`.claude/skills/adopt-config/`) is **Claude Code only**: the
skills mechanism here targets `~/.claude/skills/`, which Codex and opencode do not consume.
Codex and opencode read `AGENTS.md` (a symlink to `CLAUDE.md`), which points at *this doc*.
So all three agents share the same procedure; only Claude Code gets first-class triggering.

## Claude settings merge

- `dfm-module-core.toml` `[resources.value.seed]`: A field that Claude Code can change in its own
  UI (`/plugin`, `/config`, `/voice`, `/model`) is a seed, so a UI edit never blocks a sync. The
  managed table holds only fields that no UI writes, except `teammateMode`. That one is managed
  because a seed cannot replace a live value that opens tmux panes.
- `dfm-module-core.toml` `allowWrite = []`: The base declares an empty array under managed,
  because an identity fragment can `append` to the array only when it exists there.

## Related

- `CLAUDE.md` § *Layout & module conventions*: the checkout-symlink model.
- `dfm-module-core.toml`: the link stanzas you extend in step 4.

<a id="adding-a-module"></a>
### Adding a module

If the config needs an on/off axis no existing module covers: create
`dfm-module-<name>.toml`, register it under `[modules]` in `dfm-bundle.toml`, and select it
in `dfm/profiles/<host>.toml` for each host that wants it. `scripts/host-capability.sh`
reads the same two files, so shell gates follow automatically. See `docs/capabilities.md`.
