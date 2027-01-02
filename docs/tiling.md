# Tiling stack: AeroSpace, JankyBorders and SketchyBar

Each entry names a file and a setting, then gives the reason for the setting.
`scripts/test_tiling_config_consistency.py` checks the values that the three tools share.

- `home/.config/aerospace/aerospace.personal.toml` `bordersrc`: AeroSpace starts JankyBorders
  at startup, so `scripts/tiling-reload.sh` does not manage it.
- `home/.config/sketchybar/items/workspaces.sh` `workspaces.controller`: One hidden controller
  item subscribes to the events and updates every workspace from one aerospace query. The
  workspace items have no `script=` and no subscription, so an event does not start one
  subprocess per workspace. Badges have no `update_freq`: a new badge shows at the next
  workspace or focus change.
- `home/.config/sketchybar/plugins/aerospace.sh` `lsappinfo`: One `lsappinfo` call cost about
  270 ms of process start and IPC on the personal Mac (recorded 2026-07-17), so the script gets
  every badge in one call. With repeated verbs, `lsappinfo` prints one `StatusLabel` line per
  verb in argument order, also for an app that does not run. If that order changes, the badges
  go blank for one update instead of showing on the wrong app.
- `home/.config/sketchybar/plugins/aerospace.sh` `CONFIG_DIR`: The script reads
  `machine.env` from the SketchyBar config directory, not from `$SCRIPT_DIR/..`. The
  `plugins/` directory links into the checkout, which has no `machine.env`.
- `home/.config/sketchybar/plugins/menu_bar_hover.swift` `accessibilityDisplayShouldReduceMotion`:
  The bar slides in six frames, 100 ms in each direction, unless Reduce Motion is on. The no-op
  window reorder replaced a topmost reset: the return to clickable workspace tabs fell from about
  730 ms to about 370 ms (measured for PR #226, 2026-10-01).
- `home/.config/sketchybar/plugins/menu_bar_hover.swift` `.milliseconds(50)`: The 50 ms poll
  sets the maximum detection delay. The helper runs the SketchyBar CLI only when the menu
  visibility changes, and it exits when SketchyBar stops, so no orphan poller remains. All bars
  hide together. Independent monitors need per-display visibility.

## OmniWM (personal Mac)

`dfm/profiles/personal-mac.toml` selects `omniwm` instead of `tiling`. OmniWM refuses to manage
windows while AeroSpace runs, and its bar and borders replace SketchyBar and JankyBorders. The
AeroSpace and SketchyBar personal files stay in the repository for a rollback to `tiling`.

Without `tiling`, `dfm sync` removes the AeroSpace, SketchyBar and borders links, and
`scripts/brew-sync.sh` no longer installs `Brewfile.tiling`. dfm does not uninstall a package or
stop a service of a deselected module, so the installed apps and the `sketchybar` Homebrew
service stay until they are removed by hand. `brew services stop` removes the login agents of
SketchyBar and borders. A rollback is the profile change, `dfm sync`, `scripts/brew-sync.sh`,
`brew services start` for both, `start-at-login = true` in `aerospace.personal.toml`, and the macOS
permission for AeroSpace.

Programs that OmniWM launches inherit its macOS permissions, and it reloads `init.luau` on save, so
a write to that file can run code with control of other apps. `home/.claude/settings.d/10-personal.json`
makes Claude Code ask before it edits the OmniWM directory or `home/.local/bin/obsidian-capture`,
which `init.luau` launches, and blocks sandboxed shell commands from writing to them. An unsandboxed
shell command can still write to them. Codex has the same limit as `read` rules in the `omniwm-guard`
permission profile in `~/.codex/config.toml`, which this repository does not manage. Add any other
script that `init.luau` launches to both guards. Do not set `sandbox_mode` in `.codex/config.toml`,
because it overrides that profile.

- `home/.config/omniwm/settings.luau` `workspaces`: A supplied list replaces the default
  list, which puts workspaces 6 and 7 on a secondary display with emoji labels. All ten
  workspaces stay on the main display, as in AeroSpace. Workspace IDs are numeric, so the
  AeroSpace workspace `G` is workspace `10` with `displayName = "G"`.
- `home/.config/omniwm/init.personal.luau` `wm.keymap.set`: The custom keys stay in `init.luau`
  because OmniWM never edits that file. The app can write its own `hotkeys` list to
  `settings.luau`. An `init.luau` shortcut takes precedence over an overlapping entry there.
  Overlapping entries are `Unassigned`, because OmniWM shows an override notice for each one set.
- `home/.config/omniwm/init.personal.luau` `layout.changed`: After a switch from Dwindle, widths
  set in the same callback reach only the focused column. The handler sets them once the columns
  exist. OmniWM timers have a one-second minimum, which is too slow for a key press.
- `home/.config/omniwm/settings.luau` `defaultContainerPrimarySpan`: New Niri columns open at full
  width, so a window opened in the accordion joins it at full size.
- `home/.config/omniwm/init.personal.luau` `wm.rule`: `settings.luau` sets no app rules list,
  because a supplied `appRules` list drops the default minimum-size rules. At startup OmniWM
  puts every window without an assignment on the active workspace, so each regular app needs a rule.
  The Zen rule routes only the first window. Later windows open on the current workspace.
- `home/.config/omniwm/settings.luau` `defaultLayoutType`: Niri (scrolling columns),
  so a workspace grows to the right past the screen edge instead of shrinking each window.
  `Option+Comma` switches the workspace to Dwindle, the nearest match to AeroSpace `tiles`.
- `home/.config/omniwm/settings.luau` `edgePeekPercent`: A 3% strip of the next column
  shows at a screen edge that has columns beyond it, so off-screen windows stay visible. OmniWM
  narrows normal columns for the strip but not tabbed ones, whose far edge then leaves the screen.
  The accordion binding turns tabbed columns back to normal for this reason.
- `home/.config/omniwm/settings.luau` `gaps`, `width`: The AeroSpace gaps and the
  JankyBorders width (3 points). OmniWM uses the border width as the minimum clearance, so the
  inner gap is 6 points to keep a visible gap between two borders.
- `home/.config/omniwm/settings.luau` `floatingColor`: Everforest green, the former
  JankyBorders `active_color`. Floating windows use Everforest yellow. Inactive-window dimming
  replaces the JankyBorders `inactive_color`.
- `home/.config/omniwm/settings.luau` keeps `ipcEnabled` off. The shortcuts and bar widgets
  run inside OmniWM. Remote `omniwmctl` commands require IPC.
- `home/.config/omniwm/settings.luau` keeps one icon per app and enables Dock notification
  dots. The personal SketchyBar profile disabled badges.
- [The personal shell selector](../home/.config/omniwm/shell/shell.luau) selects
  [the forest profile](../home/.config/omniwm/shell/forest/shell.luau).
  Its 37-point bar reserves space above tiled windows. The normal window level lets the native
  menu receive clicks when revealed, and lets a borderless fullscreen window cover the bar.
  OmniWM does not track those windows, so it cannot hide the bar for them. The SketchyBar hover
  helper stays off.
  [The palette](../home/.config/omniwm/shell/forest/themes/forest.luau) keeps the dark
  SketchyBar colors in both macOS appearances.
- `home/.config/omniwm/settings.luau` `hideInNativeFullscreen`: Hides the bar while a display
  shows a native fullscreen Space, which is what most Steam games use. It is off by default.
- `home/.config/omniwm/init.personal.luau` `syncBar`: OmniWM has no setting that hides the bar for
  its own fullscreen (`Option+F`), so the handler toggles it with the focused window's state. It
  reads `visible`, because `enabled` reports only the setting and not a toggled bar.
- [The workspace widget](../home/.config/omniwm/shell/forest/widgets/workspaces/init.luau)
  centers each 20-point app icon in a 24-point slot. Focus and hover change the background
  without scaling the icons. Click an app with several windows to select a window.
- [The status widget](../home/.config/omniwm/shell/forest/widgets/status/init.luau)
  groups volume, network, battery and the local date and time. Scroll over volume to
  adjust it or click to mute. Hover over the date or time for UTC. Click the network,
  battery or clock for its panel.
- `home/.config/omniwm/init.personal.luau` `Option+Shift+`: OmniWM's default moves the window
  without following it. The binding dispatches the move and then the switch, as AeroSpace did.
- `home/.config/omniwm/init.personal.luau` `Option+Shift+H`: In Niri, a horizontal move stacks
  the window into the adjacent column, or moves it out of a shared column. `Control+Option+H`
  and `Control+Option+L` move the whole column.
- `home/.config/omniwm/init.personal.luau` `assignToWorkspaceForAllWindows`: AeroSpace moved
  every new window of a matched app. Without this flag, OmniWM routes only the first window.

### Personal keyboard shortcuts

[OmniWM reloads the configuration on save](https://omniwm.app/config/init-luau/).
There is no service `R` binding. Escape exits either mode. Service mode also exits
after one bound command.

| Keys | Action |
| --- | --- |
| Option + H/J/K/L | Focus left, down, up or right. Add Shift to move the window. |
| Option + 1 through 9 or G | Switch workspaces. Add Shift to move the window and follow it. |
| Option + F, Shift + Option + F | Toggle fullscreen or floating, respectively. |
| Option + E | Balance sizes. |
| Option + Shift + N or D | Capture a new or daily Obsidian note. |

| Layout keys | Niri | Dwindle |
| --- | --- | --- |
| Option + Comma | Switch to Dwindle. | Rotate the active split. |
| Option + Period, with or without Shift | Accordion: each tiled window in its own full-width column. | Switch to Niri and apply the accordion. |
| Option + Shift + Space | Switch to Dwindle. | Apply the accordion. |
| Option + Minus or Equal | Shrink or grow by 50 points. A vertical stack changes the focused window height. A single window or tabbed column changes column width. | Shrink or grow the focused window by Dwindle's native step. |

Press `Option+R` for resize mode. Hold `H` or `L` to change width, or `J` or `K` to
change height. Minus and Equal repeat the quick resize actions. In Niri, Shift+Minus
and Shift+Equal cycle preset sizes. `F` toggles full column width. Return exits the mode.

Press `Option+Shift+Semicolon` for service mode.

- `F` separates eligible Niri tiles into individual columns in reading order.
- `8` switches to workspace 8 in Dwindle. It puts Mail above Fantastical on the left and Messages
  on the right, with any other tiled window below Messages. Mail and Fantastical must both be tiled
  there. OmniWM refuses the change while a window on the workspace is minimized, hidden or fullscreen.
- `B` balances sizes. `C` centers the column. `L` switches layouts. `T` toggles column tabs.
- `D` toggles dimming. `O` opens or closes the overview. `S` opens settings. `W` toggles the bar.

The AeroSpace `on-focus-changed` hook that removed the border on a single-window workspace
has no OmniWM equivalent in this configuration.
