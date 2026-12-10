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
