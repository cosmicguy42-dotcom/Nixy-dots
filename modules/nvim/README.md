#  NixOS Neovim — LazyVim × Dynamic Matugen & Live-Preview Theme Switcher

Modern, portable [LazyVim](https://www.lazyvim.org/) configuration for NixOS featuring:

- **Compact `24×80`-Ready NixOS Dashboard**:
  - Crisp 3-line NixOS `` header with essential shortcuts only (`Find File`, `New File`, `Find Text`, `Recent Files`, `Config`) — renders in `<= 13` lines with zero scrolling.
  - NixOS snowflake badge (``) on `lualine` showing the active system-synced or manual theme.
- **Automatic `matugen` & System Theme Live Sync**:
  - Watches `~/.config/quickshell/colors.json`, `~/.cache/theme/colors.json`, and `~/.config/omarchy/current/colors.json` via `vim.uv.new_fs_event()`.
  - Automatically applies dynamic `matugen` highlights (`colors/matugen.lua`) when `matugen image "<path>"` generates a wallpaper palette, or loads the matching curated colorscheme when a named theme is active.
- **NvChad-Style Live-Preview Theme Switcher** (`lua/custom/theme_switcher.lua`):
  - `<leader>th` or `<leader>uC` (or `:NvTheme` / `:ThemeSwitcher`) opens a centered, borderless, padded Telescope floating theme picker.
  - `<Esc>` / `q` cancels and restores the previous theme & background; `<CR>` persists the selection to `lua/config/saved_theme.lua` (and `<leader>tO` / `:ThemeSwitcher nixos` re-enables automatic system sync).
