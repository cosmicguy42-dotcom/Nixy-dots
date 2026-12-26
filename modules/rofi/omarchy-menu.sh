HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
APPS_CACHE=""
rofi_hub_index() { local prompt="$1" sel="${2:-0}" back="${3:-1}"
  local args=(-dmenu -i -no-custom -format "i" -selected-row "$sel" -p "$prompt"
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" -kb-accept-entry "Return,KP_Enter,Right")
  [ "$back" -eq 1 ] && args+=(-kb-custom-1 "Left")
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
  rofi "${args[@]}"; }
open_ed() { nohup kitty -e nvim "$1" >/dev/null 2>&1 & }
flake_file() { [ -f "$HOME/.dotfiles/flake.nix" ] && echo "$HOME/.dotfiles/flake.nix" || echo "$HOME/nixy_dots/flake.nix"; }
run_child() { local rc=0; "$@" || rc=$?; [ "$rc" -eq 10 ] && return 10; exit 0; }
scan_desktop_apps() { local cands=("$HOME/.local/share/applications") dirs=() seen=":" d p f files=() prev_ng
  if [ -n "${XDG_DATA_DIRS:-}" ]; then
    local IFS=':'; for p in $XDG_DATA_DIRS; do [ -n "$p" ] && cands+=("$p/applications"); done; fi
  cands+=("$HOME/.nix-profile/share/applications" "/etc/profiles/per-user/$(id -un)/share/applications" "/run/current-system/sw/share/applications")
  for d in "${cands[@]}"; do [ -d "$d" ] && [[ "$seen" != *":$d:"* ]] && { seen="${seen}${d}:"; dirs+=("$d"); }; done
  [ "${#dirs[@]}" -gt 0 ] || return 0
  prev_ng="$(shopt -p nullglob || true)"; shopt -s nullglob
  for d in "${dirs[@]}"; do for f in "$d"/*.desktop "$d"/*/*.desktop; do [ -f "$f" ] && files+=("$f"); done; done
  eval "$prev_ng"
  [ "${#files[@]}" -gt 0 ] || return 0
  awk '
    function flush() {
      if (id != "" && !(id in sid)) {
        sid[id] = 1
        if (tp == "Application" && nd != "true" && hd != "true" && nm != "" && ex != "") {
          gsub(/(^|[[:space:]])%[fFuUdDnNickvm]/, "", ex); gsub(/^[[:space:]]+|[[:space:]]+$/, "", ex)
          if (ex != "" && !(tolower(nm) in snm)) { snm[tolower(nm)] = 1; printf "%s\t%s\t%s\n", nm, (tm=="true"?"1":"0"), ex }; }; }; }
    FNR == 1 { flush(); id = FILENAME; sub(/^.*\//, "", id); m = 0; tp = ""; nd = "false"; hd = "false"; tm = "false"; nm = ""; ex = "" }
    /^\[Desktop Entry\][[:space:]]*$/ { m = 1; next }
    /^\[/ { m = 0; next }
    !m { next }
    /^Type=/      { tp = substr($0, 6); sub(/[[:space:]]+$/, "", tp); next }
    /^NoDisplay=/ { nd = tolower(substr($0, 11)); sub(/[[:space:]]+$/, "", nd); next }
    /^Hidden=/    { hd = tolower(substr($0, 8)); sub(/[[:space:]]+$/, "", hd); next }
    /^Terminal=/  { tm = tolower(substr($0, 10)); sub(/[[:space:]]+$/, "", tm); next }
    /^Name=/      { if (nm == "") { nm = substr($0, 6); sub(/[[:space:]]+$/, "", nm) }; next }
    /^Exec=/      { if (ex == "") { ex = substr($0, 6); sub(/[[:space:]]+$/, "", ex) }; next }
    END { flush() }
  ' "${files[@]}" | LC_ALL=C sort -f -t $'\t' -k1,1; }
menu_apps() { [ -n "$APPS_CACHE" ] || APPS_CACHE="$(scan_desktop_apps)"
  local names=() terms=() execs=() nm tm ex idx rc=0
  while IFS=$'\t' read -r nm tm ex; do [ -n "$nm" ] && { names+=("󰀻  $nm"); terms+=("$tm"); execs+=("$ex"); }; done <<<"$APPS_CACHE"
  [ "${#names[@]}" -gt 0 ] || return 10
  idx="$(printf '%s\n' "${names[@]}" | rofi_hub_index "  Apps" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10
  if [ "$rc" -eq 0 ] && [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#names[@]}" ]; then
    if [ "${terms[$idx]}" = "1" ]; then nohup kitty -e sh -c "${execs[$idx]}" >/dev/null 2>&1 &
    else nohup sh -c "${execs[$idx]}" >/dev/null 2>&1 & fi; fi
  exit 0; }
menu_style() { local sel=0 idx rc cbar amat
  while true; do
    cbar="$(omarchy-bar-toggle status 2>/dev/null || echo quickshell)"
    amat="$(omarchy-matugen --status 2>/dev/null || echo on)"
    rc=0; idx="$(printf '%s\n' "󰔎  Theme  ▸" "  Font  ▸" "󰸉  Wallpaper" "󰏘  Dynamic Palette" "󱠂  Auto-Theme ($amat)" "󱂬  Bar ($cbar)" | rofi_hub_index "  Style" "$sel" 1)" || rc=$?
    [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0; sel="${idx:-0}"
    case "$idx" in
      0) run_child omarchy-theme menu --from-hub || continue ;; 1) run_child omarchy-font menu --from-hub || continue ;;
      2) exec omarchy-wallpaper menu ;; 3) exec omarchy-matugen ;; 4) exec omarchy-matugen --toggle-auto ;;
      5) exec omarchy-bar-toggle toggle ;; *) exit 0 ;;
    esac; done; }
menu_toggle() { local aw="off" nl="off" dn="off" gp="normal" bv="on" idx rc=0
  [ -f "$HOME/.local/state/omarchy/indicators/stay-awake" ] && aw="on"
  [ -f "$HOME/.local/state/omarchy/indicators/nightlight" ] && nl="on"
  [ -f "$HOME/.local/state/omarchy/indicators/dnd" ] && dn="on"
  [ -f "$HOME/.local/state/omarchy/toggles/no-gaps" ] && gp="0px"
  [ -f "$HOME/.local/state/omarchy/toggles/bar-off" ] && bv="off"
  idx="$(printf '%s\n' "  Stay Awake ($aw)" "󰔎  Nightlight ($nl)" "󰂛  Do Not Disturb ($dn)" "󱂬  Top Bar ($bv)" "  Zen Gaps ($gp)" "󰕾  Switch Audio Output" | rofi_hub_index "  Toggle" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-toggle-idle ;; 1) exec omarchy-toggle-nightlight ;;
    2) exec omarchy-toggle-dnd ;;  3) exec omarchy-bar-toggle visibility ;;
    4) exec omarchy-toggle-gaps ;; 5) exec omarchy-audio-switch ;; *) exit 0 ;;
  esac; }
menu_capture() { local idx rc=0
  idx="$(printf '%s\n' "󰩭  Smart Screenshot" "󰹑  Screenshot Full" "󰻂  Record Region" "󰍬  Record + Audio" "󰈈  OCR Text" "󰐲  Scan QR Code" "󰈊  Color Picker" | rofi_hub_index "  Capture" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-screenshot smart ;; 1) exec omarchy-screenshot full ;;
    2) exec omarchy-screenrecord region ;; 3) exec omarchy-screenrecord both-audio ;; 4) exec omarchy-ocr ;; 5) exec omarchy-qr ;;
    6) nohup hyprpicker -a >/dev/null 2>&1 & exit 0 ;; *) exit 0 ;;
  esac; }
menu_setup() { local sel=0 idx rc
  while true; do
    rc=0; idx="$(printf '%s\n' "󰈎  Power Profile  ▸" "󰍹  Display Scale  ▸" "󰖟  Install WebApp" "󰆴  Remove WebApp  ▸" "  NixOS Flake" "󰖲  Hyprland" "󰖲  Mango" "  Quickshell" "  Neovim" | rofi_hub_index "  Setup" "$sel" 1)" || rc=$?
    [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0; sel="${idx:-0}"
    case "$idx" in
      0) run_child omarchy-powerprofile menu --from-hub || continue ;; 1) run_child omarchy-monitor-scale menu --from-hub || continue ;;
      2) exec omarchy-webapp install ;; 3) run_child omarchy-webapp remove --from-hub || continue ;;
      4) open_ed "$(flake_file)"; exit 0 ;; 5) open_ed "$HOME/.config/hypr/hyprland.conf"; exit 0 ;;
      6) open_ed "$HOME/.config/mango/config.conf"; exit 0 ;; 7) open_ed "$HOME/.config/quickshell/shell.qml"; exit 0 ;;
      8) open_ed "$HOME/.config/nvim/init.lua"; exit 0 ;; *) exit 0 ;;
    esac; done; }
menu_nixos() { local idx rc=0
  idx="$(printf '%s\n' "  Rebuild Switch" "󰚰  Update Flake" "󰕌  Rollback" "󰃢  Garbage Collect" "󰋚  Generations" "  Edit Flake" | rofi_hub_index "  NixOS" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-nixos rebuild ;; 1) exec omarchy-nixos update ;; 2) exec omarchy-nixos rollback ;; 3) exec omarchy-nixos gc ;;
    4) exec omarchy-nixos generations ;; 5) open_ed "$(flake_file)"; exit 0 ;; *) exit 0 ;;
  esac; }
menu_system() { local idx rc=0
  idx="$(printf '%s\n' "  About NixOS" "  Lock" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown" "󰍃  Logout" | rofi_hub_index "  System" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-about ;; 1) exec omarchy-lock ;; 2) exec systemctl suspend ;; 3) exec systemctl reboot ;; 4) exec systemctl poweroff ;;
    5) if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then mmsg dispatch quit
       elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then hyprctl dispatch exit
       else loginctl terminate-user "$USER"; fi; exit 0 ;;
  esac; }
ROOT_ITEMS=(
  "󰀻  Apps  ▸" "󰔎  Style  ▸" "󰔡  Toggle  ▸" "󰄀  Capture  ▸" "󰒓  Setup  ▸" "  NixOS  ▸" "󰐥  System  ▸"
  "󰔎  Theme Switcher  ▸" "  Font Switcher  ▸" "󰏘  Dynamic Theme" "󱠂  Toggle Auto-Theme" "󰸉  Wallpaper Picker"
  "  Toggle Stay Awake" "󰔎  Toggle Nightlight" "󰂛  Toggle Do Not Disturb" "󱂬  Hide / Show Bar" "  Toggle Zen Gaps"
  "󰕾  Switch Audio Output" "󰈎  Power Profile  ▸" "󰍹  Display Scale  ▸" "󰩭  Smart Screenshot" "󰹑  Screenshot Full"
  "󰻂  Screen Record" "󰍬  Record + Audio" "󰈈  OCR Region" "󰐲  Scan QR Code" "󰈊  Color Picker"
  "󰅌  Clipboard History  ▸" "  Keybindings  ▸" "󰞅  Emoji Picker  ▸" "󰖟  Install WebApp" "󰆴  Remove WebApp  ▸"
  "  NixOS Rebuild" "󰚰  NixOS Update" "󰃢  NixOS Garbage Collect" "  About NixOS" "  NixOS Flake"
  "󰖲  Hyprland Config" "󰖲  Mango Config" "  Neovim Config" "  Lock Screen" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown"
)
main_menu() { local sel=0 idx rc
  while true; do
    rc=0; idx="$(printf '%s\n' "${ROOT_ITEMS[@]}" | rofi_hub_index "  NixOS" "$sel" 0)" || rc=$?
    [ "$rc" -ne 0 ] && exit 0
    [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#ROOT_ITEMS[@]}" ] || exit 0
    sel="$idx"
    case "${ROOT_ITEMS[$idx]}" in
      "󰀻  Apps  ▸")              menu_apps || continue ;; "󰔎  Style  ▸")             menu_style || continue ;;
      "󰔡  Toggle  ▸")            menu_toggle || continue ;; "󰄀  Capture  ▸")           menu_capture || continue ;;
      "󰒓  Setup  ▸")             menu_setup || continue ;; "  NixOS  ▸")             menu_nixos || continue ;;
      "󰐥  System  ▸")            menu_system || continue ;;
      *"Theme Switcher"*)        run_child omarchy-theme menu --from-hub || continue ;;
      *"Font Switcher"*)         run_child omarchy-font menu --from-hub || continue ;; *"Dynamic Theme"*)         exec omarchy-matugen ;;
      *"Toggle Auto-Theme"*)     exec omarchy-matugen --toggle-auto ;; *"Wallpaper Picker"*)      exec omarchy-wallpaper menu ;;
      *"Toggle Stay Awake"*)     exec omarchy-toggle-idle ;; *"Toggle Nightlight"*)     exec omarchy-toggle-nightlight ;;
      *"Toggle Do Not Disturb"*) exec omarchy-toggle-dnd ;; *"Hide / Show Bar"*)       exec omarchy-bar-toggle visibility ;;
      *"Toggle Zen Gaps"*)       exec omarchy-toggle-gaps ;; *"Switch Audio Output"*)   exec omarchy-audio-switch ;;
      *"Power Profile"*)         run_child omarchy-powerprofile menu --from-hub || continue ;;
      *"Display Scale"*)         run_child omarchy-monitor-scale menu --from-hub || continue ;;
      *"Smart Screenshot"*)      exec omarchy-screenshot smart ;; *"Screenshot Full"*)       exec omarchy-screenshot full ;;
      *"Screen Record"*)         exec omarchy-screenrecord region ;; *"Record + Audio"*)        exec omarchy-screenrecord both-audio ;;
      *"OCR Region"*)            exec omarchy-ocr ;; *"Scan QR Code"*)          exec omarchy-qr ;;
      *"Color Picker"*)          nohup hyprpicker -a >/dev/null 2>&1 & exit 0 ;;
      *"Clipboard History"*)     run_child omarchy-clipboard --from-hub || continue ;;
      *"Keybindings"*)           run_child omarchy-keybinds --from-hub || continue ;;
      *"Emoji Picker"*)          run_child omarchy-emoji --from-hub || continue ;; *"Install WebApp"*)        exec omarchy-webapp install ;;
      *"Remove WebApp"*)         run_child omarchy-webapp remove --from-hub || continue ;;
      *"NixOS Rebuild"*)         exec omarchy-nixos rebuild ;; *"NixOS Update"*)          exec omarchy-nixos update ;;
      *"NixOS Garbage Collect"*) exec omarchy-nixos gc ;; *"About NixOS"*)           exec omarchy-about ;;
      *"NixOS Flake"*)           open_ed "$(flake_file)"; exit 0 ;;
      *"Hyprland Config"*)       open_ed "$HOME/.config/hypr/hyprland.conf"; exit 0 ;;
      *"Mango Config"*)          open_ed "$HOME/.config/mango/config.conf"; exit 0 ;;
      *"Neovim Config"*)         open_ed "$HOME/.config/nvim/init.lua"; exit 0 ;; *"Lock Screen"*)           exec omarchy-lock ;;
      *"Suspend"*)               exec systemctl suspend ;; *"Reboot"*)                exec systemctl reboot ;;
      *"Shutdown"*)              exec systemctl poweroff ;;
    esac; done; }
[ "${1:-}" = "--list" ] && { printf '%s\n' "${ROOT_ITEMS[@]}"; exit 0; }
[ "${1:-}" = "--apps-list" ] && { scan_desktop_apps; exit 0; }
TARGET="main"; [[ "${1:-}" == @(--menu|-m) ]] && TARGET="${2:-main}"
if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true; exit 0; fi
case "$TARGET" in
  apps) menu_apps || main_menu ;; style) menu_style || main_menu ;; toggle) menu_toggle || main_menu ;;
  capture) menu_capture || main_menu ;; setup) menu_setup || main_menu ;; nixos) menu_nixos || main_menu ;;
  system) menu_system || main_menu ;; *) main_menu ;;
esac
