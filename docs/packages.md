# Package choices

Each entry names a file and a setting, then gives the reason for the setting.
`docs/package-mapping.md` is the historical record of the move from nix.

- `home/.config/mise/config.toml` `"npm:npm"`: Node.js 26 bundles npm 11, so a separate
  entry pins npm 12. The entry must come before `node`. mise puts the bin directories on `PATH`
  in config order, and the bundled `npm` in the `node` bin directory wins otherwise.
- `home/.config/mise/config.toml` `prune.exclude`: mise `rust` versions are rustup toolchains,
  which the `rustup` updater and each project's `rust-toolchain.toml` own. The exclusion keeps
  `mise prune` and the removal after `mise upgrade` from deleting a toolchain that a project pins.
- `home/.config/mise/config.toml` `github:duckdb/duckdb`: mise uses the github backend because
  the aqua registry had no asset rule for DuckDB 2.x. DuckDB 2.0 renamed the CLI asset to
  `duckdb-cli-<os>-<arch>.tar.gz`. The major version is pinned because duckdb.yazi v1.0.0 is
  tested on DuckDB 1.5 and 2.0 only.
- `dfm-module-core.toml` `duckdb-extension-spatial`: The duckdb.yazi previewer runs `LOAD`
  with `auto_install_extensions = false`, so dfm installs each extension. DuckDB keeps
  extensions per version, so dfm installs them again after a DuckDB upgrade.
- `home/.config/mise/config.toml` `rust-analyzer`: The Claude Code `*-lsp` plugins are shims,
  so each language server must be on `PATH`. mise installs pyright, gopls and rust-analyzer
  here, and the TypeScript and Lua servers in `home/.config/mise/conf.d/dev.toml`. swift-lsp
  needs no install, because sourcekit-lsp ships with Xcode.
- `Brewfile.personal` `cargo-fuzz`: Rust tools come from Homebrew bottles or GitHub release
  binaries (`github:xd009642/tarpaulin` in `home/.config/mise/conf.d/dev.toml`), not from
  `cargo install`. The dfm cargo updater rebuilt each cargo-installed tool from source.
- `Brewfile` `felixkratz/formulae/sketchybar`: `trusted: true` applies to the two FelixKratz
  formulae, not to the whole tap. Formula-level trust takes effect only with the fully qualified
  name.
- `homebrew/Formula/zsh-patched.rb`: Homebrew's zsh 5.9.3 echoes input to `read -s`. This formula
  adds upstream change 52468. `scripts/brew-sync.sh` copies it to the local tap `dotfiles/local`.
  Homebrew cannot link it while `zsh` is linked: run `brew unlink zsh`, then
  `brew link zsh-patched`. It does not follow new zsh releases. When a release contains 52468,
  put `brew "zsh"` back in the `Brewfile`, and remove this formula, the tap step and
  `home/.config/zsh/lib/read-silent.zsh`.
- `Brewfile` `1password-cli`: The CLI stays on Homebrew, so its update and signing cadence
  matches the 1Password app cask. This keeps the biometric and keychain integration consistent.
- `bootstrap.sh` `uninstall mise`: dfm searches `/opt/homebrew/bin` before `~/.local/bin`
  (`PROVIDER_PATH` in the dotfiles-manager source). A Homebrew mise from an older Brewfile
  would shadow the official install, so bootstrap removes it.
