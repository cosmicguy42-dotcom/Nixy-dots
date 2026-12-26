#  Nixy Dots (`/etc/nixos` · `~/.dotfiles`)

Reproducible **Omarchy-inspired NixOS + Home Manager flake** structured with a clean, classic flat `/etc/nixos/` layout (`flake.nix`, `config.nix`, `hardware-configuration.nix`, `home.nix`, `modules/*`) and human-readable one-package-per-line `with pkgs; [` lists.

## Repository Layout (`/etc/nixos`)

```text
/etc/nixos/
├── flake.nix                  # Flake entrypoint (`host`, `username`, `gpuProfile`)
├── flake.lock                 # Pinned `nixpkgs`, `home-manager` & `helium`
├── config.nix                 # System config (GPU, TLP, SDDM, Hyprland, Mango, PipeWire, Docker, fonts)
├── hardware-configuration.nix # Machine disk UUIDs & kernel modules (`nixos-generate-config`)
├── home.nix                   # User packages (strictly ONE package per line!) + GTK/cursor/MIME
├── sync-to-etc-nixos.sh       # 1-command installer into `/etc/nixos` (user-owned, no sudo to edit!)
└── modules/
    ├── hyprland.nix           # 0px Hyprland, Mango seed, keybinds, hyprlock/idle/sunset & Waybar
    ├── quickshell.nix         # Zero-fork Quickshell bar (`CPU %`, `RAM %`, `Battery %`), OSD & IPC
    ├── rofi.nix               # Unified 230px × 10 portrait Rofi hub & consolidated `omarchy-ctl`
    ├── wallpaper.nix          # Horizontal filmstrip QML (`Super+W`) & 480×270 thumbnail cache
    ├── neovim.nix             # Centered LazyVim dashboard + live 25-theme & `matugen` sync
    ├── terminal.nix           # Kitty, Foot, Yazi, Starship, Btop, Lazygit, Fastfetch & `M-d` Tmux
    └── theme.nix              # Single-source `palettes.json` + writable state bootstrap
```

---

## Install / Copy into `/etc/nixos` on This Machine

**Option A — Direct `cp` command** (backs up `/etc/nixos` first, then copies the config straight into `/etc/nixos/`):

```bash
sudo cp -a /etc/nixos /etc/nixos.bak && sudo cp -rf ~/nixy_dots/. /etc/nixos/ && sudo chown -R "$USER:users" /etc/nixos
sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

**Option B — Helper script** (backs up `/etc/nixos`, syncs, sets user ownership & Git `safe.directory`):

```bash
sudo ~/nixy_dots/sync-to-etc-nixos.sh
sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

### Everyday Workflow in `/etc/nixos`

1. **Add or remove user packages** (one package per line, organized by category):
   ```bash
   nvim /etc/nixos/home.nix
   ```
2. **Edit system-level services/drivers**:
   ```bash
   nvim /etc/nixos/config.nix
   ```
3. **Apply changes** (or use `Super + Space` → `NixOS ▸` → `Rebuild`):
   ```bash
   git -C /etc/nixos add -A
   sudo nixos-rebuild switch --flake /etc/nixos#nixos
   ```

---

## Deploying to Another NixOS PC

```bash
nix-shell -p git --run "git clone git@github.com:cosmicguy42-dotcom/Nixy-dots.git ~/nixy_dots"
# 1. Keep the new PC's real hardware-configuration.nix:
cp /etc/nixos/hardware-configuration.nix ~/nixy_dots/hardware-configuration.nix
# 2. Edit `username` and `gpuProfile` ("generic" | "intel" | "amd" | "nvidia" | "intel-nvidia-prime") in ~/nixy_dots/flake.nix
# 3. Copy into /etc/nixos/ (or run `sudo ~/nixy_dots/sync-to-etc-nixos.sh`):
sudo cp -rf ~/nixy_dots/. /etc/nixos/ && sudo chown -R "$USER:users" /etc/nixos
git -C /etc/nixos add -A
sudo nixos-rebuild switch --flake /etc/nixos#nixos --extra-experimental-features 'nix-command flakes'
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
