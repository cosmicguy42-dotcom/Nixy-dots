#  NixOS Neovim — LazyVim × 25-Theme Omarchy & Dynamic Matugen Engine

Modern, portable [LazyVim](https://www.lazyvim.org/) configuration for NixOS featuring:

- **Centered NixOS Dashboard**:
  - Dynamically centered (`width = 60`) 6-line NixOS snowflake + `NIXOS` header (`padding = 2`, `gap = 1`) with the 5 essential shortcuts (`Find File`, `New File`, `Find Text`, `Recent Files`, `Config`).
  - NixOS snowflake badge (``) on `lualine` showing the active system-synced or manual theme.
- **Full 25-Theme Official Omarchy + Dynamic `matugen` Live Sync**:
  - Watches `~/.config/quickshell/colors.json`, `~/.cache/theme/colors.json`, and `~/.config/omarchy/current/colors.json` via `vim.uv.new_fs_event()`.
  - Supports all **12 classic curated plugin themes** (`tokyo-night`, `catppuccin`, `catppuccin-latte`, `rose-pine`, `gruvbox`, `everforest`, `nord`, `kanagawa`, `matte-black`, `osaka-jade`, `ristretto`, `flexoki-light`), all **13 official 24-key Omarchy themes** (`afterglow`, `anduril-bluechip`, `ethereal`, `hackerman`, `jade-horse`, `last-horizon`, `lumon`, `lupine`, `miasma`, `solitude`, `starship`, `vantablack`, `white`), dynamic `matugen` wallpaper palettes, and any custom 24-key `colors.json` theme.
- **NvChad-Style Live-Preview Theme Switcher** (`lua/custom/theme_switcher.lua`):
  - `<leader>th` or `<leader>uC` (or `:NvTheme` / `:ThemeSwitcher`) opens a centered, borderless, padded Telescope floating theme picker across all 50 curated & official Omarchy themes.
  - `<Esc>` / `q` cancels and restores the previous theme & background; `<CR>` persists the selection to `lua/config/saved_theme.lua` (`<leader>tO` / `:ThemeSwitcher nixos` re-enables automatic system sync).
