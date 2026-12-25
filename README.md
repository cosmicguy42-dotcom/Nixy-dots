#  Nixy Dots (`~/.dotfiles` / `~/nixy_dots`)

100% reproducible, bloat-free, keyboard-first **Omarchy-inspired NixOS + Home Manager flake** featuring:

- **Sharp `0px` Hyprland + MangoWC** (`active_opacity = 1.0`, `inactive_opacity = 0.92`, snappy Bezier animations, dual-boot-safe `systemd-boot` with `canTouchEfiVariables = false`, Intel Alder Lake + NVIDIA RTX 3050 PRIME offload, TLP + RAPL power hook)
- **Live-Synced Quickshell Status Bar** (`pragma Singleton` `Theme.qml` with `FileView { watchChanges: true }` + `IpcHandler` watching writable `~/.config/quickshell/colors.json` with zero restarts)
- **Image-Only Horizontal Filmstrip Wallpaper Switcher** (`Super + Shift + W`, `0px` sharp `16:9` cards, cached thumbnails in `~/.cache/wallpaper-thumbs/`, `swww` fade transition + automatic `matugen` dynamic palette recoloring)
- **Compact `300px` Rofi Control Hub** (`Super + Space` nested `Apps / Style / Capture / Setup / System` + flat fuzzy actions, `Super + R` app launcher, `Super + Ctrl + E` emoji picker, `Super + Ctrl + V` `cliphist` clipboard, `Ctrl + Alt + K` keybindings cheatsheet)
- **Compact LazyVim + Automatic `matugen` Sync** (`<= 16`-line start screen fitting any `24×80` terminal with live `vim.uv.new_fs_event()` dynamic highlight recoloring)

---

## One-Command Fresh Install

```bash
git clone <your-repo-url> ~/.dotfiles
sudo nixos-rebuild switch --flake ~/.dotfiles#nixos
```

### Adapting to Another Machine / User

Edit just **2 lines** at the top of [`flake.nix`](./flake.nix) and drop your machine's `hardware-configuration.nix` into `hosts/<host>/`:

```nix
host = "nixos";
username = "mwx";
```

Zero `/home/<user>` paths are hardcoded anywhere in `hosts/`, `home/`, or `modules/`.

---

## Architecture Layout

```text
~/.dotfiles/
├── flake.nix                         # Portable 2-variable (`host`, `username`) flake entrypoint
├── flake.lock                        # Pinned `nixpkgs` + `home-manager` lockfile
├── hosts/
│   └── nixos/
│       ├── default.nix               # Host module aggregator
│       ├── configuration.nix         # System hardware, NVIDIA PRIME, TLP, SDDM, Hyprland, Mango, PipeWire
│       └── hardware-configuration.nix
├── home/
│   └── default.nix                   # Lean terminal-first user config, Bibata cursor, GTK, MIME
└── modules/
    ├── hyprland.nix                  # 0px Hyprland, keybinds, hyprlock, hypridle, hyprsunset & Waybar
    ├── quickshell.nix                # Quickshell bar QML bundle (`Theme.qml` FileView + IPC) & launcher
    ├── rofi.nix                      # Compact 300px Control Hub, launcher, emoji, clipboard & capture
    ├── wallpaper.nix                 # Horizontal image-only filmstrip QML, `swww` shims & thumbnail cache
    ├── neovim.nix                    # Compact LazyVim (`<=16`-line dashboard) + live `matugen` watcher
    ├── terminal.nix                  # Kitty & Foot dynamic theme includes, Yazi, Dunst & `M-d` Tmux
    └── theme.nix                     # 12 curated palettes, `matugen` pipeline & writable state bootstrap
```

---

## Keybindings

| Shortcut | Action |
| :--- | :--- |
| `Super + Return` | Launch Kitty terminal |
| `Super + Space` | Compact `300px` NixOS Control Menu (`Apps / Style / Capture / Setup / System`) |
| `Super + R` | Rofi application launcher (`drun`) |
| `Super + Shift + W` | Horizontal image-only filmstrip wallpaper picker |
| `Super + Ctrl + Space` | Cycle next wallpaper (`swww` `0.4s` fade + `matugen`) |
| `Super + Shift + T` | Theme switcher (`Matugen Dynamic` + 12 curated palettes) |
| `Super + Ctrl + E` | Emoji picker (`rofimoji` → `wl-copy`) |
| `Super + Ctrl + V` | Clipboard history (`cliphist` → `wl-copy`) |
| `Ctrl + Alt + K` | Searchable keybindings cheatsheet |
| `Super + F` / `Super + V` | Toggle floating mode on focused window |
| `Super + Shift + F` | Toggle fullscreen |
| `Super + W` / `Super + Q` | Close active window |
| `Super + E` / `Super + Y` | File manager (`pcmanfm-qt` / `yazi`) |
| `Super + B` / `Super + N` | Browser (`librewolf`) / Neovim (`LazyVim`) |
| `Super + T` / `Super + L` | Floating `btop` / Lock screen (`hyprlock`) |
| `Super + 1..9, 0` | Switch workspace `1..10` (QWERTY & AZERTY) |
| `Super + Shift + 1..9, 0` | Move window to workspace `1..10` |
| `Print` / `Shift + Print` | Region screenshot + `satty` / Fullscreen screenshot |
| `Alt + Print` | Toggle region screen recording (`wf-recorder`) |

---

## Verification

```bash
nix flake check ~/.dotfiles
```
