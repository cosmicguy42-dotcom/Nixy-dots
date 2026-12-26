export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-menu — Compact Nested + Fuzzy-Searchable NixOS Control Hub (Super+Space)
# Preserves 300px x 11 lines sharp Rofi hub (omarchy-hub.rasi)
# Categories: Apps, Style, Toggle, Capture, Setup, NixOS, System + Flat Actions
# Supports: --list | --menu {style|toggle|capture|setup|nixos|system}
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

rofi_pick() {
  local prompt="$1"
  local args=(-dmenu -i -no-custom -p "$prompt")
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
  rofi "${args[@]}"
}

open_editor() {
  local target="$1"
  nohup kitty -e nvim "$target" >/dev/null 2>&1 &
}

resolve_flake_path() {
  if [ -f "$HOME/.dotfiles/flake.nix" ]; then
    printf '%s\n' "$HOME/.dotfiles/flake.nix"
  elif [ -f "$HOME/nixy_dots/flake.nix" ]; then
    printf '%s\n' "$HOME/nixy_dots/flake.nix"
  else
    printf '%s\n' "$HOME/.dotfiles/flake.nix"
  fi
}

menu_style() {
  local auto_mat="on"
  command -v omarchy-matugen >/dev/null 2>&1 && auto_mat="$(omarchy-matugen --status || echo on)"
  local choice
  choice="$(printf '%s\n' \
    "󰔎  Theme" \
    "  Font" \
    "󰸉  Wallpaper" \
    "󰒝  Cycle Wallpaper" \
    "󰏘  Dynamic Palette" \
    "󱠂  Auto-Theme ($auto_mat)" \
    "◂  Back" | rofi_pick "  Style")" || exit 0

  case "$choice" in
    *"Theme")             exec omarchy-theme menu ;;
    *"Font")              exec omarchy-font menu ;;
    *"Wallpaper")         exec omarchy-wallpaper menu ;;
    *"Cycle Wallpaper"*)  exec cycle-wallpaper ;;
    *"Dynamic Palette"*)  exec omarchy-matugen ;;
    *"Auto-Theme"*)       exec omarchy-matugen --toggle-auto ;;
    *"Back"*)             main_menu ;;
  esac
}

menu_toggle() {
  local awake="off" night="off" dnd="off" gaps="normal" bar_vis="on"
  [ -f "$HOME/.local/state/omarchy/indicators/stay-awake" ] && awake="on"
  [ -f "$HOME/.local/state/omarchy/indicators/nightlight" ] && night="on"
  [ -f "$HOME/.local/state/omarchy/indicators/dnd" ] && dnd="on"
  [ -f "$HOME/.local/state/omarchy/toggles/no-gaps" ] && gaps="0px"
  [ -f "$HOME/.local/state/omarchy/toggles/bar-off" ] && bar_vis="off"

  local choice
  choice="$(printf '%s\n' \
    "  Stay Awake ($awake)" \
    "󰔎  Nightlight ($night)" \
    "󰂛  Do Not Disturb ($dnd)" \
    "󱂬  Top Bar ($bar_vis)" \
    "  Zen Gaps ($gaps)" \
    "󰕾  Switch Audio Output" \
    "◂  Back" | rofi_pick "  Toggle")" || exit 0

  case "$choice" in
    *"Stay Awake"*)          exec omarchy-toggle-idle ;;
    *"Nightlight"*)          exec omarchy-toggle-nightlight ;;
    *"Do Not Disturb"*)      exec omarchy-toggle-dnd ;;
    *"Top Bar"*)             exec omarchy-bar-toggle visibility ;;
    *"Zen Gaps"*)            exec omarchy-toggle-gaps ;;
    *"Switch Audio Output"*) exec omarchy-audio-switch ;;
    *"Back"*)                main_menu ;;
  esac
}

menu_capture() {
  local choice
  choice="$(printf '%s\n' \
    "󰩭  Smart Screenshot" \
    "󰹑  Screenshot Full" \
    "󰻂  Record Region" \
    "󰍬  Record + Audio" \
    "󰈈  OCR Text" \
    "󰐲  Scan QR Code" \
    "󰈊  Color Picker" \
    "◂  Back" | rofi_pick "  Capture")" || exit 0

  case "$choice" in
    *"Smart Screenshot"*) exec omarchy-screenshot smart ;;
    *"Screenshot Full"*)  exec omarchy-screenshot full ;;
    *"Record Region"*)    exec omarchy-screenrecord region ;;
    *"Record + Audio"*)   exec omarchy-screenrecord both-audio ;;
    *"OCR Text"*)         exec omarchy-ocr ;;
    *"Scan QR Code"*)     exec omarchy-qr ;;
    *"Color Picker"*)     nohup hyprpicker -a >/dev/null 2>&1 & ;;
    *"Back"*)             main_menu ;;
  esac
}

menu_setup() {
  local choice
  choice="$(printf '%s\n' \
    "󰈎  Power Profile" \
    "󰍹  Display Scale" \
    "󰖟  Install WebApp" \
    "󰆴  Remove WebApp" \
    "  NixOS Flake" \
    "󰖲  Hyprland" \
    "󰖲  Mango" \
    "  Quickshell" \
    "  Neovim" \
    "◂  Back" | rofi_pick "  Setup")" || exit 0

  case "$choice" in
    *"Power Profile"*)  exec omarchy-powerprofile menu ;;
    *"Display Scale"*)  exec omarchy-monitor-scale menu ;;
    *"Install WebApp"*) exec omarchy-webapp install ;;
    *"Remove WebApp"*)  exec omarchy-webapp remove ;;
    *"NixOS Flake"*)    open_editor "$(resolve_flake_path)" ;;
    *"Hyprland"*)       open_editor "$HOME/.config/hypr/hyprland.conf" ;;
    *"Mango"*)          open_editor "$HOME/.config/mango/config.conf" ;;
    *"Quickshell"*)     open_editor "$HOME/.config/quickshell/shell.qml" ;;
    *"Neovim"*)         open_editor "$HOME/.config/nvim/init.lua" ;;
    *"Back"*)           main_menu ;;
  esac
}

menu_nixos() {
  local choice
  choice="$(printf '%s\n' \
    "  Rebuild Switch" \
    "󰚰  Update Flake" \
    "󰕌  Rollback" \
    "󰃢  Garbage Collect" \
    "󰋚  Generations" \
    "  Edit Flake" \
    "◂  Back" | rofi_pick "  NixOS")" || exit 0

  case "$choice" in
    *"Rebuild"*)     exec omarchy-nixos rebuild ;;
    *"Update"*)      exec omarchy-nixos update ;;
    *"Rollback"*)    exec omarchy-nixos rollback ;;
    *"Garbage"*)     exec omarchy-nixos gc ;;
    *"Generations"*) exec omarchy-nixos generations ;;
    *"Edit Flake"*)  open_editor "$(resolve_flake_path)" ;;
    *"Back"*)        main_menu ;;
  esac
}

menu_system() {
  local choice
  choice="$(printf '%s\n' \
    "  About NixOS" \
    "  Lock" \
    "󰒲  Suspend" \
    "󰑓  Reboot" \
    "󰐥  Shutdown" \
    "󰍃  Logout" \
    "◂  Back" | rofi_pick "  System")" || exit 0

  case "$choice" in
    *"About NixOS"*) exec omarchy-about ;;
    *"Lock"*)        exec omarchy-lock ;;
    *"Suspend"*)     exec systemctl suspend ;;
    *"Reboot"*)      exec systemctl reboot ;;
    *"Shutdown"*)    exec systemctl poweroff ;;
    *"Logout"*)
      if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
        mmsg dispatch quit
      elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        hyprctl dispatch exit
      else
        loginctl terminate-user "$USER"
      fi
      ;;
    *"Back"*)        main_menu ;;
  esac
}

top_level_entries() {
  cat <<'EOF'
󰀻  Apps
󰔎  Style  ▸
󰔡  Toggle  ▸
󰄀  Capture  ▸
󰒓  Setup  ▸
  NixOS  ▸
󰐥  System  ▸
󰔎  Theme Switcher
  Font Switcher
󰏘  Dynamic Theme
󱠂  Toggle Auto-Theme
󰸉  Wallpaper Picker
󰒝  Cycle Wallpaper
  Toggle Stay Awake
󰔎  Toggle Nightlight
󰂛  Toggle Do Not Disturb
󱂬  Hide / Show Bar
  Toggle Zen Gaps
󰕾  Switch Audio Output
󰈎  Power Profile
󰍹  Display Scale
󰩭  Smart Screenshot
󰹑  Screenshot Full
󰻂  Screen Record
󰍬  Record + Audio
󰈈  OCR Region
󰐲  Scan QR Code
󰈊  Color Picker
󰅌  Clipboard History
  Keybindings
󰞅  Emoji Picker
󰖟  Install WebApp
󰆴  Remove WebApp
  NixOS Rebuild
󰚰  NixOS Update
󰃢  NixOS Garbage Collect
  About NixOS
  NixOS Flake
󰖲  Hyprland Config
󰖲  Mango Config
  Neovim Config
  Lock Screen
󰒲  Suspend
󰑓  Reboot
󰐥  Shutdown
EOF
}

main_menu() {
  local choice
  choice="$(top_level_entries | rofi_pick "  NixOS")" || exit 0

  case "$choice" in
    "󰀻  Apps")                 exec rofi -show drun ;;
    "󰔎  Style  ▸")             menu_style ;;
    "󰔡  Toggle  ▸")            menu_toggle ;;
    "󰄀  Capture  ▸")           menu_capture ;;
    "󰒓  Setup  ▸")             menu_setup ;;
    "  NixOS  ▸")             menu_nixos ;;
    "󰐥  System  ▸")            menu_system ;;
    *"Theme Switcher"*)        exec omarchy-theme menu ;;
    *"Font Switcher"*)         exec omarchy-font menu ;;
    *"Dynamic Theme"*)         exec omarchy-matugen ;;
    *"Toggle Auto-Theme"*)     exec omarchy-matugen --toggle-auto ;;
    *"Wallpaper Picker"*)      exec omarchy-wallpaper menu ;;
    *"Cycle Wallpaper"*)       exec cycle-wallpaper ;;
    *"Toggle Stay Awake"*)     exec omarchy-toggle-idle ;;
    *"Toggle Nightlight"*)     exec omarchy-toggle-nightlight ;;
    *"Toggle Do Not Disturb"*) exec omarchy-toggle-dnd ;;
    *"Hide / Show Bar"*)       exec omarchy-bar-toggle visibility ;;
    *"Toggle Zen Gaps"*)       exec omarchy-toggle-gaps ;;
    *"Switch Audio Output"*)   exec omarchy-audio-switch ;;
    *"Power Profile"*)         exec omarchy-powerprofile menu ;;
    *"Display Scale"*)         exec omarchy-monitor-scale menu ;;
    *"Smart Screenshot"*)      exec omarchy-screenshot smart ;;
    *"Screenshot Full"*)       exec omarchy-screenshot full ;;
    *"Screen Record"*)         exec omarchy-screenrecord region ;;
    *"Record + Audio"*)        exec omarchy-screenrecord both-audio ;;
    *"OCR Region"*)            exec omarchy-ocr ;;
    *"Scan QR Code"*)          exec omarchy-qr ;;
    *"Color Picker"*)          nohup hyprpicker -a >/dev/null 2>&1 & ;;
    *"Clipboard History"*)     exec omarchy-clipboard ;;
    *"Keybindings"*)           exec omarchy-keybinds ;;
    *"Emoji Picker"*)          exec omarchy-emoji ;;
    *"Install WebApp"*)        exec omarchy-webapp install ;;
    *"Remove WebApp"*)         exec omarchy-webapp remove ;;
    *"NixOS Rebuild"*)         exec omarchy-nixos rebuild ;;
    *"NixOS Update"*)          exec omarchy-nixos update ;;
    *"NixOS Garbage Collect"*) exec omarchy-nixos gc ;;
    *"About NixOS"*)           exec omarchy-about ;;
    *"NixOS Flake"*)           open_editor "$(resolve_flake_path)" ;;
    *"Hyprland Config"*)       open_editor "$HOME/.config/hypr/hyprland.conf" ;;
    *"Mango Config"*)          open_editor "$HOME/.config/mango/config.conf" ;;
    *"Neovim Config"*)         open_editor "$HOME/.config/nvim/init.lua" ;;
    *"Lock Screen"*)           exec omarchy-lock ;;
    *"Suspend"*)               exec systemctl suspend ;;
    *"Reboot"*)                exec systemctl reboot ;;
    *"Shutdown"*)              exec systemctl poweroff ;;
  esac
}

if [ "${1:-}" = "--list" ]; then
  top_level_entries
  exit 0
fi

TARGET_MENU="main"
if [ "${1:-}" = "--menu" ] || [ "${1:-}" = "-m" ]; then
  TARGET_MENU="${2:-main}"
fi

if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
  exit 0
fi

case "$TARGET_MENU" in
  style)   menu_style ;;
  toggle)  menu_toggle ;;
  capture) menu_capture ;;
  setup)   menu_setup ;;
  nixos)   menu_nixos ;;
  system)  menu_system ;;
  *)       main_menu ;;
esac
