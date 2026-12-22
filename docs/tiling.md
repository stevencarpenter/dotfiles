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
service stay until they are removed by hand. A rollback is the profile change, `dfm sync` and
`scripts/brew-sync.sh`.

- `home/.config/omniwm/settings.luau` `workspaces`: A supplied list replaces the default
  list, which puts workspaces 6 and 7 on a secondary display with emoji labels. All ten
  workspaces stay on the main display, as in AeroSpace. Workspace IDs are numeric, so the
  AeroSpace workspace `G` is workspace `10` with `displayName = "G"`.
- `home/.config/omniwm/init.personal.luau` `wm.rule`: `settings.luau` sets no hotkeys or app
  rules list. A supplied hotkeys list unassigns every action it omits, and a supplied
  `appRules` list drops the default minimum-size rules. `init.personal.luau` adds the AeroSpace keys and the app rules on top of
  the defaults instead; an `init.luau` shortcut takes precedence over an overlapping default.
- `home/.config/omniwm/settings.luau` `defaultLayoutType`: Niri (scrolling columns),
  so a workspace grows to the right past the screen edge instead of shrinking each window.
  `Option+Comma` switches the workspace to Dwindle, the nearest match to AeroSpace `tiles`.
- `home/.config/omniwm/settings.luau` `edgePeekPercent`: A 3% strip of the next column
  shows at a screen edge that has columns beyond it, so off-screen windows stay visible.
- `home/.config/omniwm/settings.luau` `gaps`, `width`: The AeroSpace gaps and the
  JankyBorders width (3 points). OmniWM uses the border width as the minimum clearance, so the
  inner gap is 6 points to keep a visible gap between two borders.
- `home/.config/omniwm/settings.luau` `floatingColor`: Everforest green, the former
  JankyBorders `active_color`. Floating windows use Everforest yellow. Inactive-window dimming
  replaces the JankyBorders `inactive_color`.
- `home/.config/omniwm/settings.luau` `ipcEnabled`: `omniwmctl` needs IPC, which is off
  by default.
- `home/.config/omniwm/settings.luau` `workspaceBar`: The default shell style sets the bar
  position, full width and reserved space. The settings file adds only the Dock badge dots and
  one icon per app, the two SketchyBar behaviors the style does not have.
- `home/.config/omniwm/init.personal.luau` `Option+Shift+`: OmniWM's default moves the window
  without following it. The binding dispatches the move and then the switch, as AeroSpace did.
- `home/.config/omniwm/init.personal.luau` `Option+Shift+H`: In Niri, a horizontal move stacks
  the window into the adjacent column, or moves it out of a shared column. `Control+Option+H`
  and `Control+Option+L` move the whole column.
- `home/.config/omniwm/init.personal.luau` `assignToWorkspaceForAllWindows`: AeroSpace moved
  every new window of a matched app. Without this flag, OmniWM routes only the first window.
- `home/.config/omniwm/init.personal.luau` `resize` mode: `H` and `L` change the column width
  and `J` and `K` the window height by 50 points, the AeroSpace step. They apply in Niri only.

The AeroSpace `on-focus-changed` hook that removed the border on a single-window workspace and
`layouts/workspace-8-comms.sh` have no OmniWM equivalent in this configuration. On workspace 8,
`Option+Shift+H` stacks Calendar into the Mail column.
