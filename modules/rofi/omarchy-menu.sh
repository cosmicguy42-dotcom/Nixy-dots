export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-menu — Unified NixOS Control Hub & App Launcher (Super+Space)
# Single compact 300px x 6 lines sharp Rofi hub (omarchy-hub.rasi)
# Navigation: Right / Enter = Go inside / Run | Left = Go back | Esc = Close
# Supports: --list | --apps-list | --menu {apps|style|toggle|capture|setup|nixos|system}
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

# Run rofi returning selected index on stdout and Rofi's exit code (0=accept, 10=Left/back, 1=Esc)
rofi_hub_index() {
  local prompt="$1"
  local sel_row="${2:-0}"
  local allow_back="${3:-1}"

  local args=(
    -dmenu
    -i
    -no-custom
    -format "i"
    -selected-row "$sel_row"
    -p "$prompt"
    -kb-move-char-back "Control+b"
    -kb-move-char-forward "Control+f"
    -kb-accept-entry "Return,KP_Enter,Right"
  )
  if [ "$allow_back" -eq 1 ]; then
    args+=(-kb-custom-1 "Left")
  fi
  if [ -f "$HUB_RASI" ]; then
    args+=(-theme "$HUB_RASI")
  fi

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

# Fast (<20ms) XDG .desktop scanner outputting: Name \t Terminal \t CleanExec
scan_desktop_apps() {
  local search_dirs=()
  local seen_dirs=":"
  local d xdg_part
  local user_name
  user_name="$(id -un)"

  local candidates=("$HOME/.local/share/applications")
  if [ -n "${XDG_DATA_DIRS:-}" ]; then
    local IFS=':'
    for xdg_part in $XDG_DATA_DIRS; do
      [ -n "$xdg_part" ] && candidates+=("$xdg_part/applications")
    done
  fi
  candidates+=(
    "$HOME/.nix-profile/share/applications"
    "/etc/profiles/per-user/$user_name/share/applications"
    "/run/current-system/sw/share/applications"
  )

  for d in "${candidates[@]}"; do
    [ -d "$d" ] || continue
    case "$seen_dirs" in
      *":$d:"*) continue ;;
    esac
    seen_dirs="${seen_dirs}${d}:"
    search_dirs+=("$d")
  done

  [ "${#search_dirs[@]}" -gt 0 ] || return 0

  local files=()
  local prev_nullglob
  prev_nullglob="$(shopt -p nullglob || true)"
  shopt -s nullglob
  for d in "${search_dirs[@]}"; do
    for f in "$d"/*.desktop "$d"/*/*.desktop; do
      [ -f "$f" ] && files+=("$f")
    done
  done
  eval "$prev_nullglob"

  [ "${#files[@]}" -gt 0 ] || return 0

  awk '
    function flush_entry() {
      if (id != "" && !(id in seen_id)) {
        seen_id[id] = 1
        if (etype == "Application" && nodisplay != "true" && hidden != "true" && name != "" && exec_cmd != "") {
          gsub(/(^|[[:space:]])%[fFuUdDnNickvm]/, "", exec_cmd)
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", exec_cmd)
          if (exec_cmd != "" && !(tolower(name) in seen_name)) {
            seen_name[tolower(name)] = 1
            printf "%s\t%s\t%s\n", name, (term == "true" ? "1" : "0"), exec_cmd
          }
        }
      }
    }
    FNR == 1 {
      flush_entry()
      id = FILENAME
      sub(/^.*\//, "", id)
      in_main = 0
      etype = ""; nodisplay = "false"; hidden = "false"; term = "false"; name = ""; exec_cmd = ""
    }
    /^\[Desktop Entry\][[:space:]]*$/ { in_main = 1; next }
    /^\[/ { if (in_main) in_main = 0; next }
    !in_main { next }
    /^Type=/        { val = substr($0, 6); sub(/[[:space:]]+$/, "", val); etype = val; next }
    /^NoDisplay=/   { val = tolower(substr($0, 11)); sub(/[[:space:]]+$/, "", val); nodisplay = val; next }
    /^Hidden=/      { val = tolower(substr($0, 8)); sub(/[[:space:]]+$/, "", val); hidden = val; next }
    /^Terminal=/    { val = tolower(substr($0, 10)); sub(/[[:space:]]+$/, "", val); term = val; next }
    /^Name=/        { if (name == "") { name = substr($0, 6); sub(/[[:space:]]+$/, "", name) }; next }
    /^Exec=/        { if (exec_cmd == "") { exec_cmd = substr($0, 6); sub(/[[:space:]]+$/, "", exec_cmd) }; next }
    END { flush_entry() }
  ' "${files[@]}" | LC_ALL=C sort -f -t $'\t' -k1,1
}

launch_desktop_app() {
  local is_term="$1"
  local exec_cmd="$2"
  if [ "$is_term" = "1" ]; then
    nohup kitty -e sh -c "$exec_cmd" >/dev/null 2>&1 &
  else
    nohup sh -c "$exec_cmd" >/dev/null 2>&1 &
  fi
}

APPS_CACHE=""

menu_apps() {
  local sel_row=0
  if [ -z "$APPS_CACHE" ]; then
    APPS_CACHE="$(scan_desktop_apps)"
  fi
  local names=() terms=() execs=()
  local nm tm ex
  while IFS=$'\t' read -r nm tm ex; do
    [ -n "$nm" ] || continue
    names+=("󰀻  $nm")
    terms+=("$tm")
    execs+=("$ex")
  done <<<"$APPS_CACHE"

  if [ "${#names[@]}" -eq 0 ]; then
    omarchy-osd -i "info" -m "No desktop applications found" 2>/dev/null || true
    return 10
  fi

  local idx rc
  while true; do
    rc=0
    idx="$(printf '%s\n' "${names[@]}" | rofi_hub_index "  Apps" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi
    if [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#names[@]}" ]; then
      launch_desktop_app "${terms[$idx]}" "${execs[$idx]}"
      exit 0
    fi
    exit 0
  done
}

run_child_menu() {
  local rc=0
  "$@" || rc=$?
  if [ "$rc" -eq 10 ]; then
    return 10
  fi
  exit 0
}

menu_style() {
  local sel_row=0 idx rc
  while true; do
    local cur_bar="quickshell" auto_mat="on"
    command -v omarchy-bar-toggle >/dev/null 2>&1 && cur_bar="$(omarchy-bar-toggle status || echo quickshell)"
    command -v omarchy-matugen >/dev/null 2>&1 && auto_mat="$(omarchy-matugen --status || echo on)"

    local items=(
      "󰔎  Theme  ▸"
      "  Font  ▸"
      "󰸉  Wallpaper"
      "󰏘  Dynamic Palette"
      "󱠂  Auto-Theme ($auto_mat)"
      "󱂬  Bar ($cur_bar)"
    )

    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  Style" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    sel_row="${idx:-0}"
    case "$idx" in
      0) run_child_menu omarchy-theme menu --from-hub || continue ;;
      1) run_child_menu omarchy-font menu --from-hub || continue ;;
      2) exec omarchy-wallpaper menu ;;
      3) exec omarchy-matugen ;;
      4) exec omarchy-matugen --toggle-auto ;;
      5) exec omarchy-bar-toggle toggle ;;
      *) exit 0 ;;
    esac
  done
}

menu_toggle() {
  local sel_row=0 idx rc
  while true; do
    local awake="off" night="off" dnd="off" gaps="normal" bar_vis="on"
    [ -f "$HOME/.local/state/omarchy/indicators/stay-awake" ] && awake="on"
    [ -f "$HOME/.local/state/omarchy/indicators/nightlight" ] && night="on"
    [ -f "$HOME/.local/state/omarchy/indicators/dnd" ] && dnd="on"
    [ -f "$HOME/.local/state/omarchy/toggles/no-gaps" ] && gaps="0px"
    [ -f "$HOME/.local/state/omarchy/toggles/bar-off" ] && bar_vis="off"

    local items=(
      "  Stay Awake ($awake)"
      "󰔎  Nightlight ($night)"
      "󰂛  Do Not Disturb ($dnd)"
      "󱂬  Top Bar ($bar_vis)"
      "  Zen Gaps ($gaps)"
      "󰕾  Switch Audio Output"
    )

    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  Toggle" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    case "$idx" in
      0) exec omarchy-toggle-idle ;;
      1) exec omarchy-toggle-nightlight ;;
      2) exec omarchy-toggle-dnd ;;
      3) exec omarchy-bar-toggle visibility ;;
      4) exec omarchy-toggle-gaps ;;
      5) exec omarchy-audio-switch ;;
      *) exit 0 ;;
    esac
  done
}

menu_capture() {
  local sel_row=0 idx rc
  local items=(
    "󰩭  Smart Screenshot"
    "󰹑  Screenshot Full"
    "󰻂  Record Region"
    "󰍬  Record + Audio"
    "󰈈  OCR Text"
    "󰐲  Scan QR Code"
    "󰈊  Color Picker"
  )

  while true; do
    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  Capture" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    case "$idx" in
      0) exec omarchy-screenshot smart ;;
      1) exec omarchy-screenshot full ;;
      2) exec omarchy-screenrecord region ;;
      3) exec omarchy-screenrecord both-audio ;;
      4) exec omarchy-ocr ;;
      5) exec omarchy-qr ;;
      6) nohup hyprpicker -a >/dev/null 2>&1 & exit 0 ;;
      *) exit 0 ;;
    esac
  done
}

menu_setup() {
  local sel_row=0 idx rc
  local items=(
    "󰈎  Power Profile  ▸"
    "󰍹  Display Scale  ▸"
    "󰖟  Install WebApp"
    "󰆴  Remove WebApp  ▸"
    "  NixOS Flake"
    "󰖲  Hyprland"
    "󰖲  Mango"
    "  Quickshell"
    "  Neovim"
  )

  while true; do
    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  Setup" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    sel_row="${idx:-0}"
    case "$idx" in
      0) run_child_menu omarchy-powerprofile menu --from-hub || continue ;;
      1) run_child_menu omarchy-monitor-scale menu --from-hub || continue ;;
      2) exec omarchy-webapp install ;;
      3) run_child_menu omarchy-webapp remove --from-hub || continue ;;
      4) open_editor "$(resolve_flake_path)"; exit 0 ;;
      5) open_editor "$HOME/.config/hypr/hyprland.conf"; exit 0 ;;
      6) open_editor "$HOME/.config/mango/config.conf"; exit 0 ;;
      7) open_editor "$HOME/.config/quickshell/shell.qml"; exit 0 ;;
      8) open_editor "$HOME/.config/nvim/init.lua"; exit 0 ;;
      *) exit 0 ;;
    esac
  done
}

menu_nixos() {
  local sel_row=0 idx rc
  local items=(
    "  Rebuild Switch"
    "󰚰  Update Flake"
    "󰕌  Rollback"
    "󰃢  Garbage Collect"
    "󰋚  Generations"
    "  Edit Flake"
  )

  while true; do
    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  NixOS" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    case "$idx" in
      0) exec omarchy-nixos rebuild ;;
      1) exec omarchy-nixos update ;;
      2) exec omarchy-nixos rollback ;;
      3) exec omarchy-nixos gc ;;
      4) exec omarchy-nixos generations ;;
      5) open_editor "$(resolve_flake_path)"; exit 0 ;;
      *) exit 0 ;;
    esac
  done
}

menu_system() {
  local sel_row=0 idx rc
  local items=(
    "  About NixOS"
    "  Lock"
    "󰒲  Suspend"
    "󰑓  Reboot"
    "󰐥  Shutdown"
    "󰍃  Logout"
  )

  while true; do
    rc=0
    idx="$(printf '%s\n' "${items[@]}" | rofi_hub_index "  System" "$sel_row" 1)" || rc=$?
    if [ "$rc" -eq 10 ]; then
      return 10
    elif [ "$rc" -ne 0 ]; then
      exit 0
    fi

    case "$idx" in
      0) exec omarchy-about ;;
      1) exec omarchy-lock ;;
      2) exec systemctl suspend ;;
      3) exec systemctl reboot ;;
      4) exec systemctl poweroff ;;
      5)
        if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
          mmsg dispatch quit
        elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
          hyprctl dispatch exit
        else
          loginctl terminate-user "$USER"
        fi
        exit 0
        ;;
      *) exit 0 ;;
    esac
  done
}

ROOT_ITEMS=(
  "󰀻  Apps  ▸"
  "󰔎  Style  ▸"
  "󰔡  Toggle  ▸"
  "󰄀  Capture  ▸"
  "󰒓  Setup  ▸"
  "  NixOS  ▸"
  "󰐥  System  ▸"
  "󰔎  Theme Switcher  ▸"
  "  Font Switcher  ▸"
  "󰏘  Dynamic Theme"
  "󱠂  Toggle Auto-Theme"
  "󰸉  Wallpaper Picker"
  "  Toggle Stay Awake"
  "󰔎  Toggle Nightlight"
  "󰂛  Toggle Do Not Disturb"
  "󱂬  Hide / Show Bar"
  "  Toggle Zen Gaps"
  "󰕾  Switch Audio Output"
  "󰈎  Power Profile  ▸"
  "󰍹  Display Scale  ▸"
  "󰩭  Smart Screenshot"
  "󰹑  Screenshot Full"
  "󰻂  Screen Record"
  "󰍬  Record + Audio"
  "󰈈  OCR Region"
  "󰐲  Scan QR Code"
  "󰈊  Color Picker"
  "󰅌  Clipboard History  ▸"
  "  Keybindings  ▸"
  "󰞅  Emoji Picker  ▸"
  "󰖟  Install WebApp"
  "󰆴  Remove WebApp  ▸"
  "  NixOS Rebuild"
  "󰚰  NixOS Update"
  "󰃢  NixOS Garbage Collect"
  "  About NixOS"
  "  NixOS Flake"
  "󰖲  Hyprland Config"
  "󰖲  Mango Config"
  "  Neovim Config"
  "  Lock Screen"
  "󰒲  Suspend"
  "󰑓  Reboot"
  "󰐥  Shutdown"
)

main_menu() {
  local sel_row=0 idx rc label
  while true; do
    rc=0
    idx="$(printf '%s\n' "${ROOT_ITEMS[@]}" | rofi_hub_index "  NixOS" "$sel_row" 0)" || rc=$?
    if [ "$rc" -ne 0 ]; then
      exit 0
    fi
    [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#ROOT_ITEMS[@]}" ] || exit 0
    sel_row="$idx"
    label="${ROOT_ITEMS[$idx]}"

    case "$label" in
      "󰀻  Apps  ▸")                 menu_apps || continue ;;
      "󰔎  Style  ▸")                menu_style || continue ;;
      "󰔡  Toggle  ▸")               menu_toggle || continue ;;
      "󰄀  Capture  ▸")              menu_capture || continue ;;
      "󰒓  Setup  ▸")                menu_setup || continue ;;
      "  NixOS  ▸")                menu_nixos || continue ;;
      "󰐥  System  ▸")               menu_system || continue ;;
      *"Theme Switcher"*)           run_child_menu omarchy-theme menu --from-hub || continue ;;
      *"Font Switcher"*)            run_child_menu omarchy-font menu --from-hub || continue ;;
      *"Dynamic Theme"*)            exec omarchy-matugen ;;
      *"Toggle Auto-Theme"*)        exec omarchy-matugen --toggle-auto ;;
      *"Wallpaper Picker"*)         exec omarchy-wallpaper menu ;;
      *"Toggle Stay Awake"*)        exec omarchy-toggle-idle ;;
      *"Toggle Nightlight"*)        exec omarchy-toggle-nightlight ;;
      *"Toggle Do Not Disturb"*)    exec omarchy-toggle-dnd ;;
      *"Hide / Show Bar"*)          exec omarchy-bar-toggle visibility ;;
      *"Toggle Zen Gaps"*)          exec omarchy-toggle-gaps ;;
      *"Switch Audio Output"*)      exec omarchy-audio-switch ;;
      *"Power Profile"*)            run_child_menu omarchy-powerprofile menu --from-hub || continue ;;
      *"Display Scale"*)            run_child_menu omarchy-monitor-scale menu --from-hub || continue ;;
      *"Smart Screenshot"*)         exec omarchy-screenshot smart ;;
      *"Screenshot Full"*)          exec omarchy-screenshot full ;;
      *"Screen Record"*)            exec omarchy-screenrecord region ;;
      *"Record + Audio"*)           exec omarchy-screenrecord both-audio ;;
      *"OCR Region"*)               exec omarchy-ocr ;;
      *"Scan QR Code"*)             exec omarchy-qr ;;
      *"Color Picker"*)             nohup hyprpicker -a >/dev/null 2>&1 & exit 0 ;;
      *"Clipboard History"*)        run_child_menu omarchy-clipboard --from-hub || continue ;;
      *"Keybindings"*)              run_child_menu omarchy-keybinds --from-hub || continue ;;
      *"Emoji Picker"*)             run_child_menu omarchy-emoji --from-hub || continue ;;
      *"Install WebApp"*)           exec omarchy-webapp install ;;
      *"Remove WebApp"*)            run_child_menu omarchy-webapp remove --from-hub || continue ;;
      *"NixOS Rebuild"*)            exec omarchy-nixos rebuild ;;
      *"NixOS Update"*)             exec omarchy-nixos update ;;
      *"NixOS Garbage Collect"*)    exec omarchy-nixos gc ;;
      *"About NixOS"*)              exec omarchy-about ;;
      *"NixOS Flake"*)              open_editor "$(resolve_flake_path)"; exit 0 ;;
      *"Hyprland Config"*)          open_editor "$HOME/.config/hypr/hyprland.conf"; exit 0 ;;
      *"Mango Config"*)             open_editor "$HOME/.config/mango/config.conf"; exit 0 ;;
      *"Neovim Config"*)            open_editor "$HOME/.config/nvim/init.lua"; exit 0 ;;
      *"Lock Screen"*)              exec omarchy-lock ;;
      *"Suspend"*)                  exec systemctl suspend ;;
      *"Reboot"*)                   exec systemctl reboot ;;
      *"Shutdown"*)                 exec systemctl poweroff ;;
    esac
  done
}

if [ "${1:-}" = "--list" ]; then
  printf '%s\n' "${ROOT_ITEMS[@]}"
  exit 0
fi

if [ "${1:-}" = "--apps-list" ]; then
  scan_desktop_apps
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
  apps)    menu_apps || main_menu ;;
  style)   menu_style || main_menu ;;
  toggle)  menu_toggle || main_menu ;;
  capture) menu_capture || main_menu ;;
  setup)   menu_setup || main_menu ;;
  nixos)   menu_nixos || main_menu ;;
  system)  menu_system || main_menu ;;
  *)       main_menu ;;
esac
