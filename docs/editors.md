# Editors

Each entry names a file and a setting, then gives the reason for the setting.

## Neovim

- `home/.config/nvim/lua/config/keymaps.lua` and `home/.ideavimrc`: `d`, `x`, `c` and visual `p`
  have no black-hole register mapping. Deleting and pasting then work as they do in the plain
  `vi` of a container or server. LazyVim's own mappings stay as shipped.
- `home/.config/nvim/lua/config/options.lua` `fixendofline = false`: A save writes the buffer
  byte for byte. Formatting and cleanup run only on `<leader>cf`
  (`home/.config/nvim/lua/config/keymaps.lua`), never on `:write`. `vim.g.autoformat = false`
  turns off LazyVim's format on save.
- `home/.config/nvim/lua/config/cleanup.lua` `ensure_single_final_newline`: Cleanup removes
  trailing blank lines and sets `endofline`, so the next write ends with one newline. Conform
  never changes the `endofline` flag, so no later step undoes it. An empty buffer stays a
  zero-byte file.

## IdeaVim

- `home/.ideavimrc` `ShowIntentionActions`: IdeaVim has no yank ring and no Dial equivalent.
  Use `"0p` for the last yank, and `<leader>.` (intention actions) to toggle a boolean.
- `home/.ideavimrc`: Multi-cursor uses the IntelliJ shortcuts Ctrl+G,
  Ctrl+Shift+G and Ctrl+Cmd+G, because Alt+J and Alt+K belong to AeroSpace
  (`home/.config/aerospace/aerospace.personal.toml`).
