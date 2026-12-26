#  Nixy-dots

A clean, reproducible **NixOS + Home Manager** desktop configuration inspired by [Omarchy](https://github.com/basecamp/omarchy), designed to live directly in `/etc/nixos` (`~/.dotfiles` and `~/nixy_dots` symlinked) with a **1:1 `/etc/nixos/config/` mirror of `~/.config/`**.

---

## Stack & Features

- **Compositors**: **Hyprland**, **MangoWC** & **Niri** — sharp `0px` corners, thin theme-colored borders, smooth animations, and dual-boot-safe `systemd-boot`.
- **Status Bar & OSD**: **Quickshell** top bar with workspaces, clock & calendar popup, collapsible system tray, network, Bluetooth, PipeWire audio, live **CPU %**, **RAM %**, and **Battery %** readouts, plus native volume/brightness/toggle OSD overlays (with optional **Waybar** toggle).
- **Unified Launcher (`Super + Space`)**: Single vertical **Rofi** hub (`230px × 10 lines`) with folder-tree navigation (`Right` / `Enter` to open or run, `Left` to go back, `Esc` to close) covering Apps, Themes, Toggles, Screen Capture, Setup, NixOS management, Clipboard, Emoji, and Keybindings.
- **Dynamic Theming & Wallpaper Filmstrip**:
  - **Horizontal Wallpaper Filmstrip (`Super + W`)**: Image-only `16:9` strip over `~/Pictures/wallpaper` powered by `awww`/`swww`.
  - **Live Palette Sync**: Automatic `matugen` wallpaper palette extraction plus **26 built-in themes** (`tokyo-night`, `catppuccin`, `gruvbox`, `rose-pine`, `kanagawa`, `nord`, `everforest`, `chaos-theory`, `ethereal`, `hackerman`, `matte-black`, etc.) updating the bar, WM borders, Kitty, Foot, Rofi, Btop, Dunst, and Neovim live.
- **Editor & Terminal**: **LazyVim** with a centered NixOS start screen and NvChad-style live-preview theme switcher (`<leader>th`), **Kitty**, **Foot**, **Fish** + **Starship**, **Yazi**, and **Tmux** (`Alt + d` prefix, top slanted Catppuccin bar).

---

## Directory Layout

```text
/etc/nixos/                    # Also reachable via ~/.dotfiles and ~/nixy_dots
├── flake.nix                  # Flake inputs & machine settings (host, username, gpuProfile)
├── flake.lock                 # Pinned dependency versions
├── config.nix                 # System configuration (GPU, TLP power, SDDM, audio, networking, fonts)
├── hardware-configuration.nix # Hardware scan & disk UUIDs for the current machine
├── home.nix                   # User packages (strictly one per line, grouped by category)
├── save-configs.sh            # Syncs live ~/.config/* edits back into /etc/nixos/config/
├── sync-to-etc-nixos.sh       # Installs/syncs a cloned Nixy-dots repo into /etc/nixos
├── config/                    # 1:1 human-readable mirror deployed to ~/.config/* as writable files
│   ├── nvim/                  # LazyVim + NvChad theme switcher + 15 custom colorschemes
│   ├── mango/                 # MangoWC config.conf & mango-helper.sh
│   ├── hypr/                  # hyprland.conf, hypridle.conf, hyprlock.conf, hyprsunset.conf
│   ├── niri/                  # Niri scrollable-tiling config.kdl
│   ├── kitty/                 # kitty.conf
│   ├── foot/                  # foot.ini
│   ├── tmux/                  # tmux.conf (Alt+d prefix + Catppuccin slanted top bar)
│   ├── fish/                  # Interactive fish shell config & aliases
│   ├── quickshell/            # Quickshell bar & OSD QML components
│   ├── waybar/                # Waybar config.jsonc & style.css
│   ├── rofi/                  # Rofi launcher, hub, theme, wallpaper & powermenu configs
│   ├── omarchy/               # 26 theme palettes (palettes.json) & QML wallpaper filmstrip
│   ├── matugen/               # Matugen config.toml & color template
│   ├── btop/                  # btop.conf
│   ├── dunst/                 # dunstrc
│   ├── fastfetch/             # config.jsonc
│   ├── lazygit/               # config.yml
│   ├── starship.toml          # Starship prompt configuration
│   └── XCompose               # Deployed to ~/.XCompose
├── scripts/                   # ShellCheck-verified desktop scripts packaged into $PATH
│   ├── omarchy-ctl.sh         # Multi-call dispatcher (OSD, audio, capture, toggles, lock, NixOS)
│   ├── omarchy-menu.sh        # Unified Super+Space Rofi control hub
│   ├── omarchy-theme.sh       # Live theme engine & matugen palette applier
│   ├── omarchy-wallpaper.sh   # Wallpaper switcher & thumbnail generator
│   └── quickshell-bar.sh      # Quickshell bar daemon manager
└── modules/                   # Clean Nix Home Manager modules (zero escaped config blobs)
    ├── hyprland.nix           # Polkit authentication agent wrapper
    ├── quickshell.nix         # Packages quickshell-bar CLI
    ├── rofi.nix               # Packages ShellCheck-verified omarchy-scripts
    ├── wallpaper.nix          # Bootstraps wallpaper directories & cache
    ├── neovim.nix             # Neovim LSP & Treesitter CLI toolchain
    ├── terminal.nix           # tmux-clip & collision-proof Catppuccin Tmux plugin symlink
    └── theme.nix              # Deploys ./config/* -> ~/.config/* as writable files & bootstraps theme
```

---

## Editing & Syncing App Dotfiles (`config/`)

All application configs live as plain, native files in `/etc/nixos/config/` and are deployed into `~/.config/` as **regular writable files** (not read-only `/nix/store` symlinks), so apps and live theme switchers work naturally and your changes stay 100% reproducible:

1. **Option A — Edit directly in `/etc/nixos/config/`**:
   ```bash
   nvim /etc/nixos/config/kitty/kitty.conf
   git -C /etc/nixos add -A
   sudo nixos-rebuild switch
   ```
2. **Option B — Copy any config from `~/.config/` straight into `/etc/nixos/config/`**:
   ```bash
   cp -r ~/.config/kitty/* /etc/nixos/config/kitty/
   # or sync every tracked app config in one command (skipping runtime caches & locks):
   /etc/nixos/save-configs.sh
   # or sync specific apps only:
   /etc/nixos/save-configs.sh nvim mango kitty tmux
   git -C /etc/nixos add -A
   sudo nixos-rebuild switch
   ```

---

## Deploy on a New NixOS Machine

1. **Clone the repository**:
   ```bash
   nix-shell -p git --run "git clone https://github.com/cosmicguy42-dotcom/Nixy-dots.git ~/nixy_dots"
   ```
   *(Or via SSH: `git@github.com:cosmicguy42-dotcom/Nixy-dots.git`)*

2. **Adjust machine settings in `~/nixy_dots/flake.nix`**:
   Edit `username`, `host`, and `gpuProfile` at the top of `flake.nix`:
   | `gpuProfile` | Hardware |
   | :--- | :--- |
   | `"intel-nvidia-prime"` | Hybrid Intel iGPU + NVIDIA dGPU laptop (check `intelBusId` / `nvidiaBusId` via `lspci`) |
   | `"nvidia"` | Desktop or single-GPU NVIDIA machine |
   | `"amd"` | AMD Radeon GPU / APU |
   | `"intel"` | Intel integrated graphics |
   | `"generic"` | Any other GPU or VM |

3. **Install into `/etc/nixos` and build**:
   `sync-to-etc-nixos.sh` backs up the existing `/etc/nixos`, keeps the new machine's real `hardware-configuration.nix`, and gives your user write access to `/etc/nixos`:
   ```bash
   sudo ~/nixy_dots/sync-to-etc-nixos.sh
   git -C /etc/nixos add -A
   sudo nixos-rebuild switch --flake /etc/nixos#nixos --extra-experimental-features "nix-command flakes"
   ```
   Every dotfile in `/etc/nixos/config/*` is automatically installed into `~/.config/*`!

---

## Daily Usage

Because `/etc/nixos` is owned by your user account, you can edit files and run Git commands directly without `sudo`:

- **Add or remove packages** (one package per line):
  ```bash
  nvim /etc/nixos/home.nix
  git -C /etc/nixos add -A
  sudo nixos-rebuild switch
  ```
- **Edit system settings / services**:
  ```bash
  nvim /etc/nixos/config.nix
  git -C /etc/nixos add -A
  sudo nixos-rebuild switch
  ```
- **Save live `~/.config` tweaks & push to GitHub**:
  ```bash
  /etc/nixos/save-configs.sh
  git -C /etc/nixos add -A
  git -C /etc/nixos commit -m "Update configs"
  git -C /etc/nixos push
  ```
- **Update all flake inputs & packages**:
  ```bash
  nix flake update --flake /etc/nixos
  sudo nixos-rebuild switch
  ```

---

## Keybindings

### Desktop & Windows
| Shortcut | Action |
| :--- | :--- |
| `Super + Space` | **Control Menu & Apps** (`Right` / `Enter` open, `Left` back, `Esc` close) |
| `Super + Return` | Open Kitty terminal |
| `Super + Alt + Return` | Open Kitty in the focused window's working directory |
| `Super + W` | Horizontal wallpaper filmstrip (`h` / `l` or arrows, `Enter` apply) |
| `Super + Ctrl + Space` | Cycle next wallpaper in `~/Pictures/wallpaper` |
| `Super + Shift + T` | Theme switcher (`Dynamic` + 26 built-in themes) |
| `Super + B` / `Super + N` | Open LibreWolf / Open Spotify |
| `Super + E` / `Super + Y` | Open `pcmanfm-qt` / Open `yazi` |
| `Super + Q` | Close focused window |
| `Super + F` / `Super + Shift + F` | Toggle floating window / Toggle fullscreen |
| `Super + O` | Pop out, center & pin floating window |
| `Super + L` | Lock screen |
| `Super + 1..0` | Switch to workspace `1..10` (`+ Shift` to move window) |
| `Super + LMB` / `Super + RMB` | Move / Resize window with mouse |

### Utilities, Toggles & Capture
| Shortcut | Action |
| :--- | :--- |
| `Ctrl + Alt + K` | Searchable keybindings cheatsheet |
| `Super + Ctrl + V` / `Super + Ctrl + E` | Clipboard history / Emoji picker |
| `Super + Shift + Space` | Switch keyboard layout (Mango/Niri) / Toggle bar (Hyprland) |
| `Super + Shift + Backspace` | Toggle Zen `0`-gaps mode |
| `Super + Alt + I` / `Super + Ctrl + N` | Toggle Stay-Awake inhibitor / Toggle Nightlight (`4000K`) |
| `Super + Ctrl + Alt + ,` | Toggle Do Not Disturb (Dunst) |
| `Print` / `Super + Print` | Region screenshot (`satty`) / Fullscreen screenshot |
| `Alt + Print` | Toggle screen recording |
| `Super + Ctrl + Print` / `Super + Shift + Print` | OCR text to clipboard / Color picker (`hyprpicker`) |
| `XF86AudioRaise/LowerVolume` | Adjust volume by `±1%` (with OSD) |

### Neovim & Tmux
| Shortcut | Action |
| :--- | :--- |
| `<Space>th` / `:ThemeSwitcher` | NvChad-style live-preview theme switcher in Neovim |
| `<Space>tO` | Re-sync Neovim to active system/wallpaper theme |
| `<Space>e` | Toggle Neo-tree file explorer |
| `Alt + d` | Tmux prefix (`Alt + d` then `b` / `n` for prev/next window, `r` to reload) |
