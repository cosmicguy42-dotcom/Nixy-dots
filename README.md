#  Nixy-dots

A clean, reproducible **NixOS + Home Manager** desktop configuration inspired by [Omarchy](https://github.com/basecamp/omarchy), living directly in `/etc/nixos` (`~/.dotfiles` and `~/nixy_dots` symlinked) with a **1:1 `/etc/nixos/config/` mirror of `~/.config/`**.

---

## ⚡ 1-Command Setup on Any NixOS PC (Ready in Minutes)

Clone and run **`install.sh`** — it auto-detects your `username`, `hostname`, GPU (`intel-nvidia-prime`, `nvidia`, `amd`, `intel`, or `generic`) + PCI bus IDs, preserves the PC's real `hardware-configuration.nix`, deploys all 19 app configs into `~/.config/`, rebuilds NixOS, and bootstraps themes & LazyVim automatically:

```bash
nix-shell -p git --run "git clone https://github.com/cosmicguy42-dotcom/Nixy-dots.git ~/nixy_dots && ~/nixy_dots/install.sh"
```

*(Preview hardware detection first without touching any files: `~/nixy_dots/install.sh --dry-run` — or override flags with `--user <u>`, `--host <h>`, `--gpu <profile>`, `--no-switch`.)*

---

## 🔄 Save, Apply & `cp` Commands for Every Config

Every app dotfile lives as a plain, human-readable file in `/etc/nixos/config/` and is deployed into `~/.config/` as a **writable regular file** (never locked behind read-only `/nix/store` symlinks).

### Option 1 — 1-Command Scripts (Fastest)

```bash
# Save ALL live ~/.config edits -> /etc/nixos/config, commit & push to GitHub:
/etc/nixos/save-configs.sh --push

# Or with a custom commit message (or specific apps only):
/etc/nixos/save-configs.sh -p "Update kitty & nvim"
/etc/nixos/save-configs.sh nvim mango kitty tmux

# Instantly apply /etc/nixos/config/* -> ~/.config/* in <1s (no rebuild needed):
/etc/nixos/apply-configs.sh
```

### Option 2 — Explicit `cp` Commands for Every Config (All 19 Configs)

#### A. Copy Live `~/.config` -> `/etc/nixos/config` (Save Your Edits)

```bash
# Editors, Terminals, Shell & Multiplexer
cp -rf ~/.config/nvim/{init.lua,lazyvim.json,stylua.toml,.neoconf.json,colors,lua} /etc/nixos/config/nvim/
cp -rf ~/.config/kitty/kitty.conf       /etc/nixos/config/kitty/
cp -rf ~/.config/foot/foot.ini          /etc/nixos/config/foot/
cp -rf ~/.config/tmux/tmux.conf         /etc/nixos/config/tmux/
cp -rf ~/.config/fish/config.fish       /etc/nixos/config/fish/
cp -rf ~/.config/starship.toml          /etc/nixos/config/starship.toml
cp -rf ~/.XCompose                      /etc/nixos/config/XCompose

# Window Managers (Hyprland, MangoWC, Niri)
cp -rf ~/.config/hypr/{hyprland.lua,hyprland.conf,hypridle.conf,hyprlock.conf,hyprsunset.conf} /etc/nixos/config/hypr/
cp -rf ~/.config/mango/{config.conf,scripts} /etc/nixos/config/mango/
cp -rf ~/.config/niri/config.kdl        /etc/nixos/config/niri/

# Bars, Launcher, Theme Engine & Desktop Utilities
cp -rf ~/.config/quickshell/{shell.qml,Theme.qml,Services.qml,qmldir,components} /etc/nixos/config/quickshell/
cp -rf ~/.config/waybar/{config.jsonc,style.css} /etc/nixos/config/waybar/
cp -rf ~/.config/rofi/{config.rasi,omarchy-hub.rasi,omarchy-menu.rasi,omarchy-theme.rasi,omarchy-wallpaper.rasi,power-theme.rasi,powermenu.sh} /etc/nixos/config/rofi/
cp -rf ~/.config/omarchy/palettes.json  /etc/nixos/config/omarchy/palettes.json
cp -rf ~/.config/omarchy/wallpaper-picker/shell.qml /etc/nixos/config/omarchy/wallpaper-picker/
cp -rf ~/.config/matugen/{config.toml,templates} /etc/nixos/config/matugen/
cp -rf ~/.config/btop/btop.conf         /etc/nixos/config/btop/
cp -rf ~/.config/dunst/dunstrc          /etc/nixos/config/dunst/
cp -rf ~/.config/fastfetch/config.jsonc /etc/nixos/config/fastfetch/
cp -rf ~/.config/lazygit/config.yml     /etc/nixos/config/lazygit/
```

#### B. Copy `/etc/nixos/config` -> `~/.config` (Restore / Apply Manual Copy)

```bash
mkdir -p ~/.config/{nvim,mango,hypr,niri,kitty,foot,tmux,fish,quickshell,waybar,rofi,omarchy/wallpaper-picker,matugen,btop,dunst,fastfetch,lazygit}

cp -rf /etc/nixos/config/nvim/.         ~/.config/nvim/
cp -rf /etc/nixos/config/mango/.        ~/.config/mango/
cp -rf /etc/nixos/config/hypr/.         ~/.config/hypr/
cp -rf /etc/nixos/config/niri/.         ~/.config/niri/
cp -rf /etc/nixos/config/kitty/.        ~/.config/kitty/
cp -rf /etc/nixos/config/foot/.         ~/.config/foot/
cp -rf /etc/nixos/config/tmux/.         ~/.config/tmux/
cp -rf /etc/nixos/config/fish/.         ~/.config/fish/
cp -rf /etc/nixos/config/quickshell/.   ~/.config/quickshell/
cp -rf /etc/nixos/config/waybar/.       ~/.config/waybar/
cp -rf /etc/nixos/config/rofi/.         ~/.config/rofi/
cp -rf /etc/nixos/config/omarchy/.      ~/.config/omarchy/
cp -rf /etc/nixos/config/matugen/.      ~/.config/matugen/
cp -rf /etc/nixos/config/btop/.         ~/.config/btop/
cp -rf /etc/nixos/config/dunst/.        ~/.config/dunst/
cp -rf /etc/nixos/config/fastfetch/.    ~/.config/fastfetch/
cp -rf /etc/nixos/config/lazygit/.      ~/.config/lazygit/
cp -f  /etc/nixos/config/starship.toml  ~/.config/starship.toml
cp -f  /etc/nixos/config/XCompose       ~/.XCompose
```

---

## Stack & Features

- **Compositors**: **Hyprland**, **MangoWC** & **Niri** — sharp `0px` corners, thin theme-colored borders, smooth animations, and dual-boot-safe `systemd-boot`.
- **Status Bar & OSD**: **Quickshell** top bar with workspaces, clock & calendar popup, collapsible system tray, network, Bluetooth, PipeWire audio, live **CPU %**, **RAM %**, and **Battery %** readouts, plus native volume/brightness/toggle OSD overlays (with optional **Waybar** toggle).
- **Unified Launcher (`Super + Space`)**: Single vertical **Rofi** hub (`230px × 10 lines`) with folder-tree navigation (`Right` / `Enter` to open or run, `Left` to go back, `Esc` to close) covering Apps, Themes, Toggles, Screen Capture, Setup, NixOS management, Clipboard, Emoji, and Keybindings.
- **Dynamic Theming & Wallpaper Filmstrip**:
  - **Horizontal Wallpaper Filmstrip (`Super + W`)**: Image-only `16:9` strip over `~/Pictures/wallpaper` powered by `awww`/`swww`.
  - **Live Palette Sync**: Automatic `matugen` wallpaper palette extraction plus **28 built-in themes** (`tokyo-night`, `catppuccin`, `gruvbox`, `rose-pine`, `rose-pine-moon`, `kanagawa`, `nord`, `everforest`, `chaos-theory`, `blueberry-dark`, `ethereal`, `hackerman`, `matte-black`, etc.) updating the bar, WM borders, Kitty, Foot, Rofi, Btop, Dunst, and Neovim live.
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
├── install.sh                 # 1-command full machine setup (auto-detects user, host & GPU)
├── save-configs.sh            # Syncs live ~/.config/* -> /etc/nixos/config/ (with --push)
├── apply-configs.sh           # Instantly applies /etc/nixos/config/* -> ~/.config/* (<1s)
├── sync-to-etc-nixos.sh       # Syncs a cloned repo into /etc/nixos preserving hardware config
├── config/                    # 1:1 human-readable mirror deployed to ~/.config/* as writable files
│   ├── nvim/                  # LazyVim + NvChad theme switcher + 16 custom colorschemes
│   ├── mango/                 # MangoWC config.conf & mango-helper.sh
│   ├── hypr/                  # hyprland.lua (0.57+), hyprland.conf, hypridle/lock/sunset.conf
│   ├── niri/                  # Niri scrollable-tiling config.kdl
│   ├── kitty/                 # kitty.conf
│   ├── foot/                  # foot.ini
│   ├── tmux/                  # tmux.conf (Alt+d prefix + Catppuccin slanted top bar)
│   ├── fish/                  # Interactive fish shell config & aliases
│   ├── quickshell/            # Quickshell bar & OSD QML components
│   ├── waybar/                # Waybar config.jsonc & style.css
│   ├── rofi/                  # Rofi launcher, hub, theme, wallpaper & powermenu configs
│   ├── omarchy/               # 28 theme palettes (palettes.json) & QML wallpaper filmstrip
│   ├── matugen/               # Matugen config.toml & color templates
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
- **Save live `~/.config` tweaks & push to GitHub in one command**:
  ```bash
  /etc/nixos/save-configs.sh --push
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
| `Super + Shift + T` | Theme switcher (`Dynamic` + 28 built-in themes) |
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
