#  Nixy Dots (`~/.dotfiles` / `~/nixy_dots`)

Minimal, 100% reproducible **Omarchy-inspired NixOS + Home Manager flake** built for zero-bloat single-PC or multi-PC deployment.

## Highlights

- **Sharp `0px` Hyprland + MangoWC**: `1.0`/`0.92` opacity, snappy Bezier animations, PiP & `Super+O` pop-out rules, dual-boot-safe `systemd-boot` (`canTouchEfiVariables = false`), TLP + RAPL power hooks, and multi-PC `gpuProfile` drivers.
- **Zero-Fork Quickshell Bar + Native OSD**: Event-driven `FileView` (`/proc/stat`, `/proc/meminfo`, `/proc/loadavg`, `colors.json`) + reactive `Pipewire`/`UPower`/`Mpris`/`Bluetooth` (`<= 4 forks/min`), visible `CPU %`, `RAM %`, and `Battery %`, `±1%` volume step, and `<10ms` visibility toggle.
- **Unified `Super + Space` Folder-Tree Hub**: `230px × 10 lines` `0px`-corner portrait Rofi hub with native `Apps ▸` subfolder and `Right`/`Left` arrow tree navigation.
- **Image-Only Horizontal Filmstrip (`Super + W`)**: `16:9` centered `0px`-corner QML filmstrip backed by `480×270` cached thumbnails (`swww` `0.4s` fade + live `matugen` palette sync).
- **Single-Source 25-Theme Engine + Centered LazyVim**: Single `palettes.json` + consolidated `omarchy-ctl` multi-call suite driving Kitty, Foot, Quickshell, Waybar, Rofi, Btop, Dunst, Hyprland, Mango, and Neovim (`width = 60` ` NIXOS` dashboard + high-contrast `Visual` mode).

---

## Deploying to Another NixOS PC

Zero `/home/<user>` paths are hardcoded anywhere in `hosts/`, `home/`, or `modules/`.

### Quick Single-PC Deploy

```bash
nix-shell -p git --run "git clone git@github.com:cosmicguy42-dotcom/Nixy-dots.git ~/.dotfiles"
cp /etc/nixos/hardware-configuration.nix ~/.dotfiles/hosts/nixos/hardware-configuration.nix
# Edit `hosts.nixos.username` and `hosts.nixos.gpuProfile` in ~/.dotfiles/flake.nix:
#   "generic" | "intel" | "amd" | "nvidia" | "intel-nvidia-prime"
git -C ~/.dotfiles add -A
sudo nixos-rebuild switch --flake ~/.dotfiles#nixos --extra-experimental-features 'nix-command flakes'
```

### Multi-PC Setup (Multiple Hosts in One Repo)

```bash
cd ~/.dotfiles && cp -r hosts/nixos hosts/desktop
cp /etc/nixos/hardware-configuration.nix hosts/desktop/hardware-configuration.nix
# Add `desktop = { username = "your-user"; system = "x86_64-linux"; gpuProfile = "amd"; };` to `hosts` in flake.nix
git -C ~/.dotfiles add -A
sudo nixos-rebuild switch --flake ~/.dotfiles#desktop --extra-experimental-features 'nix-command flakes'
```

---

## Architecture

```text
~/.dotfiles/
├── flake.nix                  # Multi-host roster (`username`, `gpuProfile`, PCI bus IDs)
├── flake.lock                 # Pinned `nixpkgs` + `home-manager`
├── hosts/nixos/               # Hardware scan + GPU-profile-aware system configuration
├── home/default.nix           # Lean desktop packages, Bibata cursor, GTK & MIME
└── modules/
    ├── hyprland.nix           # 0px Hyprland, Mango seed, keybinds, hyprlock/idle/sunset & Waybar
    ├── quickshell.nix         # Zero-fork Quickshell bar, OSD & IPC endpoints
    ├── rofi.nix               # Unified 230px × 10 Rofi hub & consolidated `omarchy-ctl` scripts
    ├── wallpaper.nix          # Horizontal filmstrip QML & 480×270 thumbnail cache
    ├── neovim.nix             # Centered LazyVim dashboard + live 25-theme & `matugen` sync
    ├── terminal.nix           # Kitty, Foot, Yazi, Starship, Btop, Lazygit, Fastfetch & `M-d` Tmux
    └── theme.nix              # Single-source `palettes.json` + writable state bootstrap
```

---

## Keybindings

| Shortcut | Action |
| :--- | :--- |
| `Super + Return` / `Super + Alt + Return` | Kitty terminal / Terminal in active window CWD |
| `Super + Space` | Unified `230px × 10` Control Hub & `Apps ▸` (`Right`/`Enter` = open/run, `Left` = back, `Esc` = close) |
| `Super + W` / `Super + Ctrl + Space` | Horizontal filmstrip wallpaper picker / Cycle next wallpaper |
| `Super + Shift + T` | Theme switcher (`Matugen Dynamic` + 25 official Omarchy themes) |
| `Super + Q` / `Super + F` / `Super + O` | Close window / Toggle floating / Pop-out & pin window |
| `Super + Shift + F` / `Super + Shift + Backspace` | Fullscreen / Toggle Zen `0`-gaps mode |
| `Super + Shift + Space` | Toggle status bar visibility (`<10ms` Quickshell IPC) |
| `Super + Alt + I` / `Super + Ctrl + N` | Toggle Stay-Awake inhibitor / Nightlight (`4000K`) |
| `Super + Ctrl + E` / `Super + Ctrl + V` / `Ctrl + Alt + K` | Emoji picker / Clipboard history / Keybindings cheatsheet |
| `Super + E` / `Super + Y` / `Super + B` / `Super + N` | `pcmanfm-qt` / `yazi` / `librewolf` / `spotify` |
| `Super + T` / `Super + L` | Floating `btop` / Lock screen (`omarchy-lock`) |
| `XF86AudioRaise/LowerVolume` / Bar Wheel | Fine `±1%` PipeWire volume step + native OSD |
| `Print` / `Super + Print` / `Alt + Print` | Smart screenshot + `satty` / Fullscreen / Screen record |
| `Super + Ctrl + Print` / `Super + Shift + Print` | OCR region (`tesseract`) / Color picker (`hyprpicker`) |
