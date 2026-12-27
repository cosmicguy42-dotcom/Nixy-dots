export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus" || true
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  for _ws in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
    [[ "${_ws##*/}" =~ ^wayland-[0-9]+$ ]] && [ -S "$_ws" ] && { export WAYLAND_DISPLAY="${_ws##*/}"; break; }
  done
  unset _ws
fi
if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -d "$XDG_RUNTIME_DIR/hypr" ]; then
  for _hs in "$XDG_RUNTIME_DIR/hypr"/*; do
    [ -S "$_hs/.socket.sock" ] || continue
    _hpid="$(head -n 1 "$_hs/hyprland.lock" 2>/dev/null || true)"
    if [ -n "$_hpid" ] && kill -0 "$_hpid" 2>/dev/null; then
      export HYPRLAND_INSTANCE_SIGNATURE="${_hs##*/}"
      break
    fi
  done
  unset _hs _hpid
fi

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
APPS_CACHE=""
rofi_hub_index() { local prompt="$1" sel="${2:-0}" back="${3:-1}"
  local args=(-dmenu -i -no-custom -format "i" -selected-row "$sel" -p "$prompt"
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" -kb-accept-entry "Return,KP_Enter,Right")
  [ "$back" -eq 1 ] && args+=(-kb-custom-1 "Left")
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
  rofi "${args[@]}"; }
open_ed() { nohup kitty -e nvim "$1" >/dev/null 2>&1 & }
nixos_dir() { if [ -f /etc/nixos/flake.nix ]; then echo "/etc/nixos"; elif [ -f "$HOME/.dotfiles/flake.nix" ]; then echo "$HOME/.dotfiles"; else echo "$HOME/nixy_dots"; fi; }
home_file() { local d; d="$(nixos_dir)"; if [ -f "$d/home.nix" ]; then echo "$d/home.nix"; else echo "$d/flake.nix"; fi; }
flake_file() { echo "$(nixos_dir)/flake.nix"; }
hypr_file() { if [ -f "$HOME/.config/hypr/hyprland.lua" ]; then echo "$HOME/.config/hypr/hyprland.lua"; else echo "$HOME/.config/hypr/hyprland.conf"; fi; }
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
  local names=() terms=() execs=() nm tm ex short idx rc=0
  while IFS=$'\t' read -r nm tm ex; do
    [ -n "$nm" ] || continue
    short="$nm"; [ "${#short}" -gt 19 ] && short="${short:0:18}…"
    names+=("󰀻  $short"); terms+=("$tm"); execs+=("$ex")
  done <<<"$APPS_CACHE"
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
    rc=0; idx="$(printf '%s\n' "󰔎  Theme  ▸" "  Font  ▸" "󰸉  Wallpaper" "󰏘  Dynamic Theme" "󱠂  Auto ($amat)" "󱂬  Bar ($cbar)" | rofi_hub_index "  Style" "$sel" 1)" || rc=$?
    [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0; sel="${idx:-0}"
    case "$idx" in
      0) run_child omarchy-theme menu --from-hub || continue ;;
      1) run_child omarchy-font menu --from-hub || continue ;;
      2) exec omarchy-wallpaper menu ;;
      3) exec omarchy-matugen ;;
      4) exec omarchy-matugen --toggle-auto ;;
      5) exec omarchy-bar-toggle toggle ;;
      *) exit 0 ;;
    esac; done; }
menu_toggle() { local aw="off" nl="off" dn="off" gp="on" bv="on" idx rc=0
  [ -f "$HOME/.local/state/omarchy/indicators/stay-awake" ] && aw="on"
  [ -f "$HOME/.local/state/omarchy/indicators/nightlight" ] && nl="on"
  [ -f "$HOME/.local/state/omarchy/indicators/dnd" ] && dn="on"
  [ -f "$HOME/.local/state/omarchy/toggles/no-gaps" ] && gp="0px"
  [ -f "$HOME/.local/state/omarchy/toggles/bar-off" ] && bv="off"
  idx="$(printf '%s\n' "  Awake ($aw)" "󰔎  Night ($nl)" "󰂛  DND ($dn)" "󱂬  Bar ($bv)" "  Gaps ($gp)" "󰕾  Audio Out" | rofi_hub_index "  Toggle" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-toggle-idle ;; 1) exec omarchy-toggle-nightlight ;;
    2) exec omarchy-toggle-dnd ;;  3) exec omarchy-bar-toggle visibility ;;
    4) exec omarchy-toggle-gaps ;; 5) exec omarchy-audio-switch ;; *) exit 0 ;;
  esac; }
menu_capture() { local idx rc=0
  idx="$(printf '%s\n' "󰩭  Screenshot" "󰹑  Full Screen" "󰻂  Record" "󰍬  Rec + Audio" "󰈈  OCR Text" "󰐲  Scan QR" "󰈊  Color Pick" | rofi_hub_index "  Capture" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  export OMARCHY_FROM_MENU=1
  case "$idx" in
    0) exec omarchy-screenshot smart ;; 1) exec omarchy-screenshot full ;;
    2) exec omarchy-screenrecord region ;; 3) exec omarchy-screenrecord both-audio ;;
    4) exec omarchy-ocr ;; 5) exec omarchy-qr ;;
    6) nohup sh -c 'sleep 0.35; exec hyprpicker -a' >/dev/null 2>&1 & exit 0 ;; *) exit 0 ;;
  esac; }
menu_setup() { local sel=0 idx rc
  while true; do
    rc=0; idx="$(printf '%s\n' "󰈎  Power  ▸" "󰍹  Scale  ▸" "󰖟  Add WebApp" "󰆴  Del WebApp  ▸" "  Packages" "  NixOS Flake" "󰖲  Hyprland" "󰖲  Mango" "  Quickshell" "  Neovim" | rofi_hub_index "  Setup" "$sel" 1)" || rc=$?
    [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0; sel="${idx:-0}"
    case "$idx" in
      0) run_child omarchy-powerprofile menu --from-hub || continue ;;
      1) run_child omarchy-monitor-scale menu --from-hub || continue ;;
      2) exec omarchy-webapp install ;;
      3) run_child omarchy-webapp remove --from-hub || continue ;;
      4) open_ed "$(home_file)"; exit 0 ;; 5) open_ed "$(flake_file)"; exit 0 ;;
      6) open_ed "$(hypr_file)"; exit 0 ;; 7) open_ed "$HOME/.config/mango/config.conf"; exit 0 ;;
      8) open_ed "$HOME/.config/quickshell/shell.qml"; exit 0 ;; 9) open_ed "$HOME/.config/nvim/init.lua"; exit 0 ;;
      *) exit 0 ;;
    esac; done; }
menu_nixos() { local idx rc=0
  idx="$(printf '%s\n' "  Rebuild" "󰚰  Update" "󰕌  Rollback" "󰃢  Clean Store" "󰋚  Generations" "  Packages" "  Edit Flake" | rofi_hub_index "  NixOS" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-nixos rebuild ;; 1) exec omarchy-nixos update ;;
    2) exec omarchy-nixos rollback ;; 3) exec omarchy-nixos gc ;;
    4) exec omarchy-nixos generations ;; 5) open_ed "$(home_file)"; exit 0 ;;
    6) open_ed "$(flake_file)"; exit 0 ;; *) exit 0 ;;
  esac; }
menu_system() { local idx rc=0
  idx="$(printf '%s\n' "  About" "  Lock" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown" "󰍃  Logout" | rofi_hub_index "  System" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-about ;; 1) exec omarchy-lock ;;
    2) exec systemctl suspend ;; 3) exec systemctl reboot ;; 4) exec systemctl poweroff ;;
    5) if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then mmsg dispatch quit
       elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then hyprctl dispatch exit
       else loginctl terminate-user "$USER"; fi; exit 0 ;;
  esac; }
ROOT_ITEMS=(
  "󰀻  Apps  ▸" "󰔎  Style  ▸" "󰔡  Toggle  ▸" "󰄀  Capture  ▸" "󰒓  Setup  ▸"
  "  NixOS  ▸" "󰅌  Clipboard  ▸" "󰞅  Emoji  ▸" "  Keybinds  ▸" "󰐥  System  ▸"
  "󰔎  Theme  ▸" "  Font  ▸" "󰏘  Dynamic Theme" "󱠂  Auto-Theme" "󰸉  Wallpaper"
  "  Stay Awake" "󰔎  Nightlight" "󰂛  Do Not Disturb" "󱂬  Hide / Show Bar" "  Zen Gaps"
  "󰕾  Audio Output" "󰈎  Power  ▸" "󰍹  Scale  ▸" "󰩭  Screenshot" "󰹑  Full Screen"
  "󰻂  Record" "󰍬  Rec + Audio" "󰈈  OCR Text" "󰐲  Scan QR" "󰈊  Color Pick"
  "󰖟  Add WebApp" "󰆴  Del WebApp  ▸" "  NixOS Rebuild" "󰚰  NixOS Update" "󰃢  NixOS Clean"
  "  About NixOS" "  NixOS Packages" "  NixOS Flake" "󰖲  Hyprland Conf" "󰖲  Mango Conf" "  Neovim Conf"
  "  Lock Screen" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown"
)
main_menu() { local sel=0 idx rc
  while true; do
    rc=0; idx="$(printf '%s\n' "${ROOT_ITEMS[@]}" | rofi_hub_index "  NixOS" "$sel" 0)" || rc=$?
    [ "$rc" -ne 0 ] && exit 0
    [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#ROOT_ITEMS[@]}" ] || exit 0
    sel="$idx"
    case "${ROOT_ITEMS[$idx]}" in
      "󰀻  Apps  ▸")          menu_apps || continue ;;
      "󰔎  Style  ▸")         menu_style || continue ;;
      "󰔡  Toggle  ▸")        menu_toggle || continue ;;
      "󰄀  Capture  ▸")       menu_capture || continue ;;
      "󰒓  Setup  ▸")         menu_setup || continue ;;
      "  NixOS  ▸")         menu_nixos || continue ;;
      "󰅌  Clipboard  ▸")     run_child omarchy-clipboard --from-hub || continue ;;
      "󰞅  Emoji  ▸")         run_child omarchy-emoji --from-hub || continue ;;
      "  Keybinds  ▸")      run_child omarchy-keybinds --from-hub || continue ;;
      "󰐥  System  ▸")        menu_system || continue ;;
      "󰔎  Theme  ▸")         run_child omarchy-theme menu --from-hub || continue ;;
      "  Font  ▸")          run_child omarchy-font menu --from-hub || continue ;;
      *"Dynamic Theme"*)     exec omarchy-matugen ;;
      *"Auto-Theme"*)        exec omarchy-matugen --toggle-auto ;;
      *"Wallpaper"*)         exec omarchy-wallpaper menu ;;
      *"Stay Awake"*)        exec omarchy-toggle-idle ;;
      *"Nightlight"*)        exec omarchy-toggle-nightlight ;;
      *"Do Not Disturb"*)    exec omarchy-toggle-dnd ;;
      *"Hide / Show Bar"*)   exec omarchy-bar-toggle visibility ;;
      *"Zen Gaps"*)          exec omarchy-toggle-gaps ;;
      *"Audio Output"*)      exec omarchy-audio-switch ;;
      "󰈎  Power  ▸")         run_child omarchy-powerprofile menu --from-hub || continue ;;
      "󰍹  Scale  ▸")         run_child omarchy-monitor-scale menu --from-hub || continue ;;
      *"Full Screen"*)       OMARCHY_FROM_MENU=1 exec omarchy-screenshot full ;;
      *"Screenshot"*)        OMARCHY_FROM_MENU=1 exec omarchy-screenshot smart ;;
      *"Rec + Audio"*)       OMARCHY_FROM_MENU=1 exec omarchy-screenrecord both-audio ;;
      *"Record"*)            OMARCHY_FROM_MENU=1 exec omarchy-screenrecord region ;;
      *"OCR Text"*)          OMARCHY_FROM_MENU=1 exec omarchy-ocr ;;
      *"Scan QR"*)           OMARCHY_FROM_MENU=1 exec omarchy-qr ;;
      *"Color Pick"*)        nohup sh -c 'sleep 0.35; exec hyprpicker -a' >/dev/null 2>&1 & exit 0 ;;
      *"Add WebApp"*)        exec omarchy-webapp install ;;
      *"Del WebApp"*)        run_child omarchy-webapp remove --from-hub || continue ;;
      *"NixOS Rebuild"*)     exec omarchy-nixos rebuild ;;
      *"NixOS Update"*)      exec omarchy-nixos update ;;
      *"NixOS Clean"*)       exec omarchy-nixos gc ;;
      *"About NixOS"*)       exec omarchy-about ;;
      *"NixOS Packages"*)    open_ed "$(home_file)"; exit 0 ;;
      *"NixOS Flake"*)       open_ed "$(flake_file)"; exit 0 ;;
      *"Hyprland Conf"*)     open_ed "$(hypr_file)"; exit 0 ;;
      *"Mango Conf"*)        open_ed "$HOME/.config/mango/config.conf"; exit 0 ;;
      *"Neovim Conf"*)       open_ed "$HOME/.config/nvim/init.lua"; exit 0 ;;
      *"Lock Screen"*)       exec omarchy-lock ;;
      *"Suspend"*)           exec systemctl suspend ;;
      *"Reboot"*)            exec systemctl reboot ;;
      *"Shutdown"*)          exec systemctl poweroff ;;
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
