#  Nixy Dots (`~/.dotfiles` / `~/nixy_dots`)

100% reproducible, bloat-free, keyboard-first **Omarchy-inspired NixOS + Home Manager flake** built for instant deployment across one or many NixOS machines.

### Highlights

- **Sharp `0px` Hyprland + MangoWC**: `active_opacity = 1.0`, `inactive_opacity = 0.92`, snappy Bezier animations, Picture-in-Picture & `Super + O` pop-out window rules, dual-boot-safe `systemd-boot` (`canTouchEfiVariables = false`), TLP power management, and multi-PC `gpuProfile` hardware abstraction.
- **Native Quickshell Bar + OSD + Live Theme Engine**: `pragma Singleton` `Theme.qml` (`FileView { watchChanges: true }` + `IpcHandler`) watching writable `~/.config/quickshell/colors.json`, live `CPU %`, `RAM %`, and `Battery %` bar readouts, `±1%` fine volume step, native click-through `OsdOverlay` (`volume`, `brightness`, `mic`, `nightlight`, `stay-awake`, `dnd`, `gaps`, `power-profile`), `<10ms` bar visibility toggle, and active-only indicators.
- **Image-Only Horizontal Filmstrip Wallpaper Changer**: `Super + W` (or `Super + Shift + W`) opens a centered `0px`-corner `16:9` horizontal filmstrip backed by `480×270` cached thumbnails (`~/.cache/wallpaper-thumbs/`), applying selections via `swww` (`0.4s` fade) + automatic `matugen` dynamic palette recoloring.
- **25 Official Omarchy Themes + Dynamic `matugen` Pipeline**: All 25 official Omarchy palettes (`tokyo-night`, `catppuccin`, `catppuccin-latte`, `gruvbox`, `rose-pine`, `everforest`, `nord`, `kanagawa`, `matte-black`, `osaka-jade`, `ristretto`, `flexoki-light`, `afterglow`, `anduril-bluechip`, `ethereal`, `hackerman`, `jade-horse`, `last-horizon`, `lumon`, `lupine`, `miasma`, `solitude`, `starship`, `vantablack`, `white`) + live wallpaper-derived `matugen` palettes written in-place (preserving file inodes).
- **Centered LazyVim + Live 25-Theme & `matugen` Sync**: Centered 6-line ` NIXOS` start screen (`width = 60`), NvChad-style live-preview `:ThemeSwitcher`, and `vim.uv.new_fs_event()` live recoloring across all open Neovim instances.

---

## Deploying to Another NixOS PC

Zero `/home/<user>` paths are hardcoded anywhere in `hosts/`, `home/`, or `modules/`. Hardware GPU drivers are controlled cleanly via `gpuProfile` in [`flake.nix`](./flake.nix).

### Step 1 — Push from This PC to Git

Create an empty repository on GitHub / Codeberg / GitLab, then push from `~/.dotfiles`:

```bash
cd ~/.dotfiles
git remote add origin <your-git-repo-url>
git push -u origin main
```

---

### Step 2 — Deploy on Another NixOS PC (Quick Single-Host Method)

On your new NixOS machine:

1. **Open a temporary shell with `git` (if not installed yet) and clone into `~/.dotfiles`:**
   ```bash
   nix-shell -p git --run "git clone <your-git-repo-url> ~/.dotfiles"
   cd ~/.dotfiles
   ```

2. **Copy the new PC's own hardware scan (CRITICAL — never use another PC's disk UUIDs!):**
   ```bash
   cp /etc/nixos/hardware-configuration.nix ~/.dotfiles/hosts/nixos/hardware-configuration.nix
   ```

3. **Edit `username` and `gpuProfile` at the top of `flake.nix`:**
   ```nix
   hosts = {
     nixos = {
       username = "your-username";   # <-- your Linux username on the new PC
       system = "x86_64-linux";
       gpuProfile = "generic";       # <-- choose: "generic" | "intel" | "amd" | "nvidia" | "intel-nvidia-prime"
     };
   };
   ```

   | `gpuProfile` | When to Use |
   | :--- | :--- |
   | `"generic"` | Any standard laptop/desktop, ThinkPad, or VM (universal KMS + Mesa) |
   | `"intel"` | Intel integrated Iris Xe / UHD or Intel Arc GPU (`intel-media-driver` + `vpl-gpu-rt`) |
   | `"amd"` | AMD Radeon GPU or Ryzen APU (`amdgpu` + Mesa RADV) |
   | `"nvidia"` | Desktop PC with a standalone NVIDIA GPU (proprietary driver, no PRIME offload) |
   | `"intel-nvidia-prime"` | Hybrid Intel + NVIDIA Optimus laptop (also set `intelBusId` / `nvidiaBusId` if different) |

4. **Stage your changes in Git (CRITICAL: Nix Flakes ignore untracked files in a Git repo!):**
   ```bash
   git -C ~/.dotfiles add -A
   ```

5. **Build and activate everything (System + Home Manager + Themes + Quickshell + Neovim) in one command:**
   ```bash
   sudo nixos-rebuild switch --flake ~/.dotfiles#nixos \
     --extra-experimental-features 'nix-command flakes'
   ```
   *(After the first switch, `nix-command` and `flakes` are enabled permanently, so future rebuilds only need `sudo nixos-rebuild switch --flake ~/.dotfiles#nixos` or `Super + Space` → `NixOS` → `Rebuild`!)*

---

### Step 3 — Clean Multi-PC Setup (Manage Multiple PCs in One Repo)

If you want **both** your laptop (`#nixos`) and a second machine (e.g., `#desktop` or `#thinkpad`) to live side-by-side in the same Git repository:

1. **Create a host folder for the new PC using its own `hardware-configuration.nix`:**
   ```bash
   cd ~/.dotfiles
   cp -r hosts/nixos hosts/desktop
   cp /etc/nixos/hardware-configuration.nix hosts/desktop/hardware-configuration.nix
   ```

2. **Add `desktop` to the `hosts` attrset in `flake.nix`:**
   ```nix
   hosts = {
     nixos = {
       username = "mwx";
       system = "x86_64-linux";
       gpuProfile = "intel-nvidia-prime";
       intelBusId = "PCI:0:2:0";
       nvidiaBusId = "PCI:1:0:0";
     };

     desktop = {
       username = "mwx";
       system = "x86_64-linux";
       gpuProfile = "amd";
     };
   };
   ```

3. **Stage the new host folder in Git and switch using `#desktop`:**
   ```bash
   git -C ~/.dotfiles add -A
   sudo nixos-rebuild switch --flake ~/.dotfiles#desktop \
     --extra-experimental-features 'nix-command flakes'
   ```

---

## Architecture Layout

```text
~/.dotfiles/
├── flake.nix                         # Multi-host roster (`username`, `gpuProfile`, bus IDs)
├── flake.lock                        # Pinned `nixpkgs` + `home-manager` lockfile
├── hosts/
│   └── nixos/
│       ├── default.nix               # Host module aggregator
│       ├── configuration.nix         # GPU-profile-aware system config, TLP, SDDM, Hyprland, Mango, PipeWire
│       └── hardware-configuration.nix
├── home/
│   └── default.nix                   # Bloat-free user config, Bibata cursor, GTK, MIME & CLI toolchain
└── modules/
    ├── hyprland.nix                  # 0px Hyprland (`1.0`/`0.92` opacity), keybinds, rules, hyprlock/idle/sunset
    ├── quickshell.nix                # Quickshell bar + OSD + visibility/indicators IPC (`Theme.qml` FileView)
    ├── rofi.nix                      # 300px × 6 lines Control Hub (`Apps/Style/Toggle/Capture/Setup/NixOS/System`)
    ├── wallpaper.nix                 # Horizontal image-only filmstrip QML, `swww` shims & 480x270 thumbnail cache
    ├── neovim.nix                    # Centered LazyVim dashboard + live 25-theme & `matugen` watcher
    ├── terminal.nix                  # Kitty & Foot dynamic includes, Yazi, Starship, Btop, Lazygit, Fastfetch & `M-d` Tmux
    └── theme.nix                     # 25 official Omarchy palettes, `matugen` pipeline & writable state bootstrap
```

---

## Dynamic `matugen` & 25-Theme Pipeline

All live color files (`~/.config/quickshell/colors.json`, `~/.cache/theme/colors.json`, `~/.config/current-theme/*`, `~/.config/omarchy/current/*`, `~/.config/btop/themes/current.theme`, `~/.config/kitty/current-theme.conf`, `~/.config/foot/current-theme.ini`) are initialized by Home Manager activation as **real writable files** (never read-only `/nix/store` symlinks) and updated **in-place** so file inodes stay intact:

- **Quickshell**: `Theme.qml` watches `~/.config/quickshell/colors.json` via `FileView { watchChanges: true }` + `IpcHandler { target: "theme" }` — zero restarts.
- **Neovim**: `lua/custom/theme_switcher.lua` watches `~/.config/quickshell/colors.json` & `~/.cache/theme/colors.json` via `vim.uv.new_fs_event()` — instant live recoloring across all 25 Omarchy palettes and `matugen`.
- **Terminals & WMs**: Kitty (`kitten @` sockets + `/dev/pts/*` OSC broadcast + `*.auto.conf` portal links), Foot, Rofi, Dunst, Btop, Hyprland, and MangoWC all update in one command.

---

## Keybindings Reference

| Shortcut | Action |
| :--- | :--- |
| `Super + Return` / `Super + Alt + Return` | Launch Kitty terminal / Terminal in active window's CWD |
| `Super + Space` | Compact `300px` NixOS Control Menu (`Apps / Style / Toggle / Capture / Setup / NixOS / System`) |
| `Super + R` | Rofi application launcher (`drun`) |
| `Super + W` / `Super + Shift + W` | Image-only horizontal filmstrip wallpaper changer |
| `Super + Ctrl + Space` | Cycle next wallpaper (`swww` `0.4s` fade + `matugen`) |
| `Super + Shift + T` | Theme switcher (`Matugen Dynamic` + 25 official Omarchy themes) |
| `Super + F` / `Super + O` | Toggle floating window / Pop-out & pin active window (`omarchy-window-pop`) |
| `Super + Shift + F` | Toggle fullscreen |
| `Super + Shift + Backspace` | Toggle Zen `0`-gaps mode (`omarchy-toggle-gaps`) |
| `Super + Shift + Space` | Toggle status bar visibility (`<10ms` Quickshell IPC) |
| `Super + Alt + I` / `Super + Ctrl + N` | Toggle Stay-Awake idle lock inhibitor / Nightlight (`4000K`) |
| `XF86AudioRaise/LowerVolume` / Bar Wheel | Fine `±1%` PipeWire audio volume step + native OSD |
| `Super + Ctrl + O` / `Super + Ctrl + C` | Open `Toggle` submenu / Open `Capture` submenu |
| `Super + Ctrl + E` / `Super + Ctrl + V` | Emoji picker (`rofimoji`) / Clipboard history (`cliphist`) |
| `Ctrl + Alt + K` | Searchable keybindings cheatsheet |
| `Super + Q` | Close active window |
| `Super + E` / `Super + Y` | File manager (`pcmanfm-qt` / `yazi`) |
| `Super + B` / `Super + N` | Browser (`librewolf`) / Music (`spotify`) |
| `Super + T` / `Super + L` | Floating `btop` / Lock screen (`omarchy-lock`) |
| `Super + 1..9, 0` (`+ Shift`) | Switch / Move window to workspace `1..10` (QWERTY & AZERTY) |
| `Print` / `Super + Print` | Smart/Region screenshot + `satty` / Fullscreen screenshot |
| `Super + Ctrl + Print` / `Super + Shift + Print` | Screen OCR (`tesseract` → clipboard) / Color picker (`hyprpicker`) |
| `Alt + Print` | Toggle screen recording (`omarchy-screenrecord`) |

---

## Verification & Troubleshooting

- **Validate the entire flake before rebuilding**:
  ```bash
  nix flake check ~/.dotfiles
  ```
- **`path '.../hosts/<name>' does not exist` error**:
  Inside a Git repository, Nix Flakes **only see Git-tracked files**. Always run `git -C ~/.dotfiles add -A` after adding or copying `hardware-configuration.nix` or a new `hosts/<name>/` folder!
- **Dual-Boot EFI Safety**:
  `boot.loader.efi.canTouchEfiVariables = false` is set by default so NixOS installs `systemd-boot` cleanly to `/boot/EFI/BOOT/BOOTX64.EFI` without overwriting motherboard NVRAM entries for Windows or other OSes. If your new PC uses GRUB instead of `systemd-boot`, adjust Section 3 in `hosts/<host>/configuration.nix` to match `/etc/nixos/configuration.nix` from that machine's installer.
- **Finding NVIDIA PRIME Bus IDs on another Optimus laptop**:
  Run `nix-shell -p pciutils --run "lspci | grep -E 'VGA|3D'"` and convert hex `00:02.0` / `01:00.0` to decimal `"PCI:0:2:0"` / `"PCI:1:0:0"` in `flake.nix`.
