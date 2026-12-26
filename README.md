#  Nixy-dots

A clean, reproducible **NixOS + Home Manager** desktop configuration inspired by [Omarchy](https://github.com/basecamp/omarchy), designed to live directly in `/etc/nixos` with a simple, readable file layout.

---

## Stack & Features

- **Compositors**: **Hyprland** & **MangoWC** — sharp `0px` corners, thin theme-colored borders, smooth animations, and dual-boot-safe `systemd-boot`.
- **Status Bar & OSD**: **Quickshell** top bar with workspaces, clock & calendar popup, collapsible system tray, network, Bluetooth, PipeWire audio, live **CPU %**, **RAM %**, and **Battery %** readouts, plus native volume/brightness/toggle OSD overlays (with optional **Waybar** toggle).
- **Unified Launcher (`Super + Space`)**: Single vertical **Rofi** hub with folder-tree navigation (`Right` / `Enter` to open or run, `Left` to go back, `Esc` to close) covering Apps, Themes, Toggles, Screen Capture, Setup, NixOS management, Clipboard, Emoji, and Keybindings.
- **Dynamic Theming & Wallpaper Filmstrip**:
  - **Horizontal Wallpaper Filmstrip (`Super + W`)**: Image-only `16:9` strip over `~/Pictures/wallpaper` powered by `awww`/`swww`.
  - **Live Palette Sync**: Automatic `matugen` wallpaper palette extraction plus **26 built-in themes** (`tokyo-night`, `catppuccin`, `gruvbox`, `rose-pine`, `kanagawa`, `nord`, `everforest`, `chaos-theory`, `ethereal`, `hackerman`, `matte-black`, etc.) updating the bar, WM borders, Kitty, Foot, Rofi, Btop, Dunst, and Neovim live.
- **Editor & Terminal**: **LazyVim** with a centered NixOS start screen and NvChad-style live-preview theme switcher (`<leader>th`), **Kitty**, **Foot**, **Fish** + **Starship**, **Yazi**, and **Tmux** (`Alt + d` prefix, top slanted Catppuccin bar).

---

## Directory Layout

```text
/etc/nixos/
├── flake.nix                  # Flake inputs & machine settings (host, username, gpuProfile)
├── flake.lock                 # Pinned dependency versions
├── config.nix                 # System configuration (GPU, TLP power, SDDM, audio, networking, fonts)
├── hardware-configuration.nix # Hardware scan & disk UUIDs for the current machine
├── home.nix                   # User packages (one per line, grouped by category), cursor, GTK & MIME
├── sync-to-etc-nixos.sh       # Helper script to install/sync the repo into /etc/nixos
└── modules/
    ├── hyprland.nix           # Hyprland, MangoWC config seed, keybinds, hyprlock/idle/sunset & Waybar
    ├── quickshell.nix         # Quickshell bar, OSD overlay & IPC handlers
    ├── rofi.nix               # Unified Rofi control hub & desktop helper scripts (omarchy-ctl)
    ├── wallpaper.nix          # Horizontal wallpaper filmstrip QML & thumbnail cache
    ├── neovim.nix             # LazyVim config, centered dashboard & live theme/matugen sync
    ├── terminal.nix           # Kitty, Foot, Tmux (Alt+d + Catppuccin), Starship, Fastfetch & Dunst
    └── theme.nix              # 25 theme palettes (palettes.json) & theme state bootstrap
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

---

## Daily Usage

Because `/etc/nixos` is owned by your user account, you can edit files and run Git commands directly without `sudo`:

- **Add or remove packages**:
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
- **Update all flake inputs & packages**:
  ```bash
  nix flake update --flake /etc/nixos
  sudo nixos-rebuild switch
  ```
- **Test a package temporarily without installing it**:
  ```bash
  nix shell nixpkgs#<package>
  ```
- **Commit & push changes to GitHub**:
  ```bash
  git -C /etc/nixos add -A
  git -C /etc/nixos commit -m "Update config"
  git -C /etc/nixos push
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
| `Super + Shift + Space` | Switch keyboard layout (Mango) / Toggle bar (Hyprland) |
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
