UID_NUM="$(id -u)"
USER_NAME="$(id -un)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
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
if [ -z "${MANGO_INSTANCE_SIGNATURE:-}" ]; then
  for _ms in "$XDG_RUNTIME_DIR"/mango-[0-9]*.sock; do
    [ -S "$_ms" ] || continue
    _mpid="${_ms##*/mango-}"; _mpid="${_mpid%.sock}"
    if [[ "$_mpid" =~ ^[0-9]+$ ]] && kill -0 "$_mpid" 2>/dev/null; then
      export MANGO_INSTANCE_SIGNATURE="$_ms"
      break
    fi
  done
  unset _ms _mpid
fi
export XDG_DATA_DIRS="${XDG_DATA_DIRS:+$XDG_DATA_DIRS:}$HOME/.local/share:/etc/profiles/per-user/$USER_NAME/share:$HOME/.nix-profile/share:/run/current-system/sw/share"

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
APPS_CACHE=""
get_active_icon_theme() {
  local sdir="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy" raw=""
  if [ -f "$sdir/icon-theme" ]; then
    raw="$(tr -d '[:space:]' < "$sdir/icon-theme" || true)"
  fi
  if [ -z "$raw" ] && [ -f "$sdir/icon-variant" ]; then
    raw="$(tr -d '[:space:]' < "$sdir/icon-variant" || true)"
  fi
  case "$raw" in
    dark|Maxy-Mono-Dark) printf 'Maxy-Mono-Dark\n' ;;
    blue|Maxy-Mono-Blue|"") printf 'Maxy-Mono-Blue\n' ;;
    *) printf '%s\n' "$raw" ;;
  esac
}
rofi_hub_index() { local prompt="$1" sel="${2:-0}" back="${3:-1}" itheme show_ic=0 a; shift 3 || true
  itheme="$(get_active_icon_theme)"
  for a in "$@"; do [ "$a" = "-show-icons" ] && show_ic=1; done
  local args=(-dmenu -i -no-custom -icon-theme "$itheme" -format "i" -selected-row "$sel" -p "$prompt"
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" -kb-accept-entry "Return,KP_Enter,Right")
  if [ "$show_ic" -eq 1 ]; then args+=(-show-icons); else args+=(-no-show-icons); fi
  [ "$back" -eq 1 ] && args+=(-kb-custom-1 "Left")
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
  args+=("$@")
  rofi "${args[@]}"; }
open_ed() { nohup kitty -e nvim "$1" >/dev/null 2>&1 & }
nixos_dir() { if [ -f /etc/nixos/flake.nix ]; then echo "/etc/nixos"; elif [ -f "$HOME/.dotfiles/flake.nix" ]; then echo "$HOME/.dotfiles"; else echo "$HOME/Projects/maxy_dots"; fi; }
home_file() { local d; d="$(nixos_dir)"; if [ -f "$d/home.nix" ]; then echo "$d/home.nix"; else echo "$d/flake.nix"; fi; }
flake_file() { echo "$(nixos_dir)/flake.nix"; }
hypr_file() { if [ -f "$HOME/.config/hypr/hyprland.lua" ]; then echo "$HOME/.config/hypr/hyprland.lua"; else echo "$HOME/.config/hypr/hyprland.conf"; fi; }
run_child() { local rc=0; "$@" || rc=$?; [ "$rc" -eq 10 ] && return 10; exit 0; }
scan_desktop_apps() { local cands=("$HOME/.local/share/applications") dirs=() seen=":" d p f files=() prev_ng
  if [ -n "${XDG_DATA_DIRS:-}" ]; then
    local IFS=':'; for p in $XDG_DATA_DIRS; do [ -n "$p" ] && cands+=("$p/applications"); done; fi
  cands+=("$HOME/.nix-profile/share/applications" "/etc/profiles/per-user/$USER_NAME/share/applications" "/run/current-system/sw/share/applications")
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
          if (ex != "" && !(tolower(nm) in snm)) { snm[tolower(nm)] = 1; printf "%s\t%s\t%s\t%s\n", nm, (tm=="true"?"1":"0"), ex, (ic!=""?ic:"application-x-executable") }; }; }; }
    FNR == 1 { flush(); id = FILENAME; sub(/^.*\//, "", id); m = 0; tp = ""; nd = "false"; hd = "false"; tm = "false"; nm = ""; ex = ""; ic = "" }
    /^\[Desktop Entry\][[:space:]]*$/ { m = 1; next }
    /^\[/ { m = 0; next }
    !m { next }
    /^Type=/      { tp = substr($0, 6); sub(/[[:space:]]+$/, "", tp); next }
    /^NoDisplay=/ { nd = tolower(substr($0, 11)); sub(/[[:space:]]+$/, "", nd); next }
    /^Hidden=/    { hd = tolower(substr($0, 8)); sub(/[[:space:]]+$/, "", hd); next }
    /^Terminal=/  { tm = tolower(substr($0, 10)); sub(/[[:space:]]+$/, "", tm); next }
    /^Name=/      { if (nm == "") { nm = substr($0, 6); sub(/[[:space:]]+$/, "", nm) }; next }
    /^Icon=/      { if (ic == "") { ic = substr($0, 6); sub(/[[:space:]]+$/, "", ic) }; next }
    /^Exec=/      { if (ex == "") { ex = substr($0, 6); sub(/[[:space:]]+$/, "", ex) }; next }
    END { flush() }
  ' "${files[@]}" | LC_ALL=C sort -f -t $'\t' -k1,1; }
collect_icon_theme_dirs() {
  local itheme="$1" roots=() r seen=":" p
  local IFS=':'
  for p in ${XDG_DATA_DIRS:-}; do
    [ -n "$p" ] && [ -d "$p/icons/$itheme" ] && [[ "$seen" != *":$p/icons/$itheme:"* ]] && { seen="${seen}$p/icons/$itheme:"; roots+=("$p/icons/$itheme"); }
  done
  for r in "$HOME/.local/share/icons/$itheme" "/etc/profiles/per-user/$USER_NAME/share/icons/$itheme" "$HOME/.nix-profile/share/icons/$itheme" "/run/current-system/sw/share/icons/$itheme"; do
    [ -d "$r" ] && [[ "$seen" != *":$r:"* ]] && { seen="${seen}$r:"; roots+=("$r"); }
  done
  printf '%s\n' "${roots[@]}"
}
resolve_app_icon() {
  local ic="${1:-application-x-executable}" base r sub
  shift || true
  if [[ "$ic" == /* ]] && [ -f "$ic" ]; then
    base="${ic##*/}"; base="${base%.*}"
  else
    base="${ic%.png}"; base="${base%.svg}"; base="${base%.xpm}"
  fi
  for r in "$@"; do
    [ -n "$r" ] || continue
    for sub in "128x128/apps/$base.png" "64x64/apps/$base.png" "48x48/apps/$base.png" "apps/scalable/$base.svg" "preferences/scalable/$base.svg" "places/scalable/$base.svg" "devices/scalable/$base.svg" "status/scalable/$base.svg" "categories/scalable/$base.svg"; do
      if [ -f "$r/$sub" ]; then
        printf '%s\n' "$r/$sub"
        return 0
      fi
    done
  done
  if [[ "$ic" == /* ]] && [ -f "$ic" ]; then
    printf '%s\n' "$ic"
  else
    printf '%s\n' "${base:-application-x-executable}"
  fi
}
menu_apps() { local from_root="${1:-1}" itheme
  itheme="$(get_active_icon_theme)"
  [ -n "$APPS_CACHE" ] || APPS_CACHE="$(scan_desktop_apps)"
  local tdirs=() d
  while IFS= read -r d; do [ -n "$d" ] && tdirs+=("$d"); done < <(collect_icon_theme_dirs "$itheme")
  local shorts=() rics=() terms=() execs=() nm tm ex ic ric short i idx rc=0 count=0
  while IFS=$'\t' read -r nm tm ex ic; do
    [ -n "$nm" ] || continue
    short="$nm"; [ "${#short}" -gt 42 ] && short="${short:0:41}…"
    ric="$(resolve_app_icon "${ic:-application-x-executable}" "${tdirs[@]}")"
    shorts+=("$short"); rics+=("$ric")
    terms+=("$tm"); execs+=("$ex"); count=$((count + 1))
  done <<<"$APPS_CACHE"
  [ "$count" -gt 0 ] || return 10
  idx="$(
    for i in "${!shorts[@]}"; do
      printf '%s\0icon\x1f%s\n' "${shorts[$i]}" "${rics[$i]}"
    done | rofi_hub_index " " 0 "$from_root" -show-icons -icon-theme "$itheme"
  )" || rc=$?
  [ "$rc" -eq 10 ] && return 10
  if [ "$rc" -eq 0 ] && [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "$count" ]; then
    if [ "${terms[$idx]}" = "1" ]; then nohup kitty -e sh -c "${execs[$idx]}" >/dev/null 2>&1 &
    else nohup sh -c "${execs[$idx]}" >/dev/null 2>&1 & fi; fi
  exit 0; }
menu_island() { local idx rc=0
  idx="$(printf '%s\n' \
    "󰝚  Full Control Hub (Super+I)" \
    "󰕾  Sound & Mini-Cava (Super+M)" \
    "󰸉  Wallpapers Filmstrip (Super+W)" \
    "󰔎  Themes & Glass Icons (Super+T)" \
    "󰤨  Wi-Fi & Network (Super+Shift+N)" \
    "  Bluetooth (Super+Shift+B)" \
    | rofi_hub_index "  Island" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec quickshell-bar island hub ;;
    1) exec quickshell-bar compact sound ;;
    2) exec quickshell-bar compact walls ;;
    3) exec quickshell-bar compact theme ;;
    4) exec quickshell-bar compact network ;;
    5) exec quickshell-bar compact bt ;;
    *) exit 0 ;;
  esac; }
menu_style() { local sel=0 idx rc amat itheme ivar="blue"
  while true; do
    amat="$(omarchy-matugen --status 2>/dev/null || echo on)"
    itheme="$(get_active_icon_theme)"
    [ "$itheme" = "Maxy-Mono-Dark" ] && ivar="dark" || ivar="blue"
    rc=0; idx="$(printf '%s\n' "󰔎  Themes & Icons (Super+T)" "󰸉  Wallpapers (Super+W)" "󰀻  Glass Icons: Light Blue" "󰀻  Glass Icons: Dark & Grey" "  Font  ▸" "󰏘  Dynamic Theme" "󱠂  Auto ($amat)" | rofi_hub_index "  Style ($ivar)" "$sel" 1)" || rc=$?
    [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0; sel="${idx:-0}"
    case "$idx" in
      0) exec quickshell-bar compact theme ;;
      1) exec quickshell-bar compact walls ;;
      2) command -v maxy-icon-theme >/dev/null 2>&1 && exec maxy-icon-theme blue || exit 0 ;;
      3) command -v maxy-icon-theme >/dev/null 2>&1 && exec maxy-icon-theme dark || exit 0 ;;
      4) run_child omarchy-font menu --from-hub || continue ;;
      5) exec omarchy-matugen ;;
      6) exec omarchy-matugen --toggle-auto ;;
      *) exit 0 ;;
    esac; done; }
menu_toggle() { local aw="off" nl="off" dn="off" gp="on" idx rc=0
  [ -f "$HOME/.local/state/omarchy/indicators/stay-awake" ] && aw="on"
  [ -f "$HOME/.local/state/omarchy/indicators/nightlight" ] && nl="on"
  [ -f "$HOME/.local/state/omarchy/indicators/dnd" ] && dn="on"
  [ -f "$HOME/.local/state/omarchy/toggles/no-gaps" ] && gp="0px"
  idx="$(printf '%s\n' "󰝚  Dynamic Island Hub (Super+I)" "󰕾  Island: Sound (Super+M)" "󰸉  Island: Wallpapers (Super+W)" "󰔎  Island: Themes (Super+T)" "󰤨  Island: Wi-Fi (Super+Shift+N)" "  Island: Bluetooth (Super+Shift+B)" "  Awake ($aw)" "󰔎  Night ($nl)" "󰂛  DND ($dn)" "  Gaps ($gp)" | rofi_hub_index "  Toggle" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec quickshell-bar island hub ;; 1) exec quickshell-bar compact sound ;;
    2) exec quickshell-bar compact walls ;; 3) exec quickshell-bar compact theme ;;
    4) exec quickshell-bar compact network ;; 5) exec quickshell-bar compact bt ;;
    6) exec omarchy-toggle-idle ;; 7) exec omarchy-toggle-nightlight ;;
    8) exec omarchy-toggle-dnd ;; 9) exec omarchy-toggle-gaps ;;
    *) exit 0 ;;
  esac; }
menu_capture() { local idx rc=0
  idx="$(printf '%s\n' "󰩭  Screenshot Region" "󰹑  Full Screen" "󰖯  Active Window" "󰏫  Region & Annotate" "󰻂  Record" "󰍬  Rec + Audio" "󰈈  OCR Text" "󰐲  Scan QR" "󰈊  Color Pick" | rofi_hub_index "  Capture" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  export OMARCHY_FROM_MENU=1
  case "$idx" in
    0) exec omarchy-cmd-screenshot smart ;; 1) exec omarchy-cmd-screenshot fullscreen ;;
    2) exec omarchy-cmd-screenshot window ;; 3) exec omarchy-cmd-screenshot smart --edit ;;
    4) exec omarchy-screenrecord region ;; 5) exec omarchy-screenrecord both-audio ;;
    6) exec omarchy-ocr ;; 7) exec omarchy-qr ;;
    8) nohup sh -c 'sleep 0.25; exec hyprpicker -a' >/dev/null 2>&1 & exit 0 ;; *) exit 0 ;;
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
  idx="$(printf '%s\n' "  Rebuild Active Profile" "  Switch to Maxy" "  Switch to Nixy" "󰚰  Update" "󰕌  Rollback" "󰃢  Clean Store" "󰋚  Generations" "  Packages" "  Edit Flake" | rofi_hub_index "  NixOS" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-nixos rebuild ;; 1) exec omarchy-nixos rebuild-maxy ;; 2) exec omarchy-nixos rebuild-nixy ;;
    3) exec omarchy-nixos update ;;  4) exec omarchy-nixos rollback ;;     5) exec omarchy-nixos gc ;;
    6) exec omarchy-nixos generations ;; 7) open_ed "$(home_file)"; exit 0 ;;
    8) open_ed "$(flake_file)"; exit 0 ;; *) exit 0 ;;
  esac; }
menu_system() { local idx rc=0
  idx="$(printf '%s\n' "  About" "  Lock" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown" "󰍃  Logout" | rofi_hub_index "  System" 0 1)" || rc=$?
  [ "$rc" -eq 10 ] && return 10; [ "$rc" -ne 0 ] && exit 0
  case "$idx" in
    0) exec omarchy-about ;; 1) exec omarchy-lock-screen ;;
    2) exec systemctl suspend ;; 3) exec systemctl reboot ;; 4) exec systemctl poweroff ;;
    5) if [ -n "${MANGO_INSTANCE_SIGNATURE:-}" ] || pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then mmsg dispatch quit
       elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then hyprctl dispatch exit
       elif command -v niri >/dev/null 2>&1 && [ -n "${NIRI_SOCKET:-}" ]; then niri msg action quit -s
       else loginctl terminate-user "$USER_NAME"; fi; exit 0 ;;
  esac; }
ROOT_ITEMS=(
  "󰀻  Apps  ▸" "󰝚  Dynamic Island  ▸" "󰔎  Style  ▸" "󰔡  Toggle  ▸" "󰄀  Capture  ▸" "󰒓  Setup  ▸"
  "  NixOS  ▸" "󰅌  Clipboard  ▸" "󰞅  Emoji  ▸" "  Keybinds  ▸" "󰐥  System  ▸"
  "󰝚  Island: Full Hub (Super+I)" "󰕾  Island: Sound & Audio (Super+M)" "󰸉  Island: Wallpapers (Super+W)"
  "󰔎  Island: Themes (Super+T)" "󰤨  Island: Wi-Fi & Network (Super+Shift+N)" "  Island: Bluetooth (Super+Shift+B)"
  "󰀻  Glass Icons: Light Blue" "󰀻  Glass Icons: Dark & Grey" "  Font  ▸"
  "󰏘  Dynamic Theme" "󱠂  Auto-Theme"
  "  Stay Awake" "󰔎  Nightlight" "󰂛  Do Not Disturb" "  Zen Gaps"
  "󰈎  Power  ▸" "󰍹  Scale  ▸" "󰩭  Screenshot" "󰹑  Full Screen" "󰏫  Screenshot & Annotate"
  "󰻂  Record" "󰍬  Rec + Audio" "󰈈  OCR Text" "󰐲  Scan QR" "󰈊  Color Pick"
  "󰖟  Add WebApp" "󰆴  Del WebApp  ▸" "  NixOS Rebuild" "󰚰  NixOS Update" "󰃢  NixOS Clean"
  "  About NixOS" "  NixOS Packages" "  NixOS Flake" "󰖲  Hyprland Conf" "󰖲  Mango Conf" "  Neovim Conf"
  "  Lock Screen" "󰒲  Suspend" "󰑓  Reboot" "󰐥  Shutdown"
)
main_menu() { local sel=0 idx rc
  while true; do
    rc=0; idx="$(printf '%s\n' "${ROOT_ITEMS[@]}" | rofi_hub_index "  Maxy" "$sel" 0)" || rc=$?
    [ "$rc" -ne 0 ] && exit 0
    [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#ROOT_ITEMS[@]}" ] || exit 0
    sel="$idx"
    case "${ROOT_ITEMS[$idx]}" in
      "󰀻  Apps  ▸")                        menu_apps 1 || continue ;;
      "󰝚  Dynamic Island  ▸")              menu_island || continue ;;
      "󰔎  Style  ▸")                       menu_style || continue ;;
      "󰔡  Toggle  ▸")                      menu_toggle || continue ;;
      "󰄀  Capture  ▸")                     menu_capture || continue ;;
      "󰒓  Setup  ▸")                       menu_setup || continue ;;
      "  NixOS  ▸")                       menu_nixos || continue ;;
      "󰅌  Clipboard  ▸")                   run_child omarchy-clipboard --from-hub || continue ;;
      "󰞅  Emoji  ▸")                       run_child omarchy-emoji --from-hub || continue ;;
      "  Keybinds  ▸")                    run_child omarchy-keybinds --from-hub || continue ;;
      "󰐥  System  ▸")                      menu_system || continue ;;
      *"Island: Full Hub"*)                exec quickshell-bar island hub ;;
      *"Island: Sound"*)                   exec quickshell-bar compact sound ;;
      *"Island: Wallpapers"*)              exec quickshell-bar compact walls ;;
      *"Island: Themes"*)                  exec quickshell-bar compact theme ;;
      *"Island: Wi-Fi"*)                   exec quickshell-bar compact network ;;
      *"Island: Bluetooth"*)               exec quickshell-bar compact bt ;;
      "󰀻  Glass Icons: Light Blue")        command -v maxy-icon-theme >/dev/null 2>&1 && exec maxy-icon-theme blue || exit 0 ;;
      "󰀻  Glass Icons: Dark & Grey")       command -v maxy-icon-theme >/dev/null 2>&1 && exec maxy-icon-theme dark || exit 0 ;;
      "  Font  ▸")                        run_child omarchy-font menu --from-hub || continue ;;
      *"Dynamic Theme"*)                   exec omarchy-matugen ;;
      *"Auto-Theme"*)                      exec omarchy-matugen --toggle-auto ;;
      *"Stay Awake"*)                      exec omarchy-toggle-idle ;;
      *"Nightlight"*)                      exec omarchy-toggle-nightlight ;;
      *"Do Not Disturb"*)                  exec omarchy-toggle-dnd ;;
      *"Zen Gaps"*)                        exec omarchy-toggle-gaps ;;
      "󰈎  Power  ▸")                       run_child omarchy-powerprofile menu --from-hub || continue ;;
      "󰍹  Scale  ▸")                       run_child omarchy-monitor-scale menu --from-hub || continue ;;
      *"Screenshot & Annotate"*)           OMARCHY_FROM_MENU=1 exec omarchy-cmd-screenshot smart --edit ;;
      *"Full Screen"*)                     OMARCHY_FROM_MENU=1 exec omarchy-cmd-screenshot fullscreen ;;
      *"Screenshot"*)                      OMARCHY_FROM_MENU=1 exec omarchy-cmd-screenshot smart ;;
      *"Rec + Audio"*)                     OMARCHY_FROM_MENU=1 exec omarchy-screenrecord both-audio ;;
      *"Record"*)                          OMARCHY_FROM_MENU=1 exec omarchy-screenrecord region ;;
      *"OCR Text"*)                        OMARCHY_FROM_MENU=1 exec omarchy-ocr ;;
      *"Scan QR"*)                         OMARCHY_FROM_MENU=1 exec omarchy-qr ;;
      *"Color Pick"*)                      nohup sh -c 'sleep 0.25; exec hyprpicker -a' >/dev/null 2>&1 & exit 0 ;;
      *"Add WebApp"*)                      exec omarchy-webapp install ;;
      *"Del WebApp"*)                      run_child omarchy-webapp remove --from-hub || continue ;;
      *"NixOS Rebuild"*)                   exec omarchy-nixos rebuild ;;
      *"NixOS Update"*)                    exec omarchy-nixos update ;;
      *"NixOS Clean"*)                     exec omarchy-nixos gc ;;
      *"About NixOS"*)                     exec omarchy-about ;;
      *"NixOS Packages"*)                  open_ed "$(home_file)"; exit 0 ;;
      *"NixOS Flake"*)                     open_ed "$(flake_file)"; exit 0 ;;
      *"Hyprland Conf"*)                   open_ed "$(hypr_file)"; exit 0 ;;
      *"Mango Conf"*)                      open_ed "$HOME/.config/mango/config.conf"; exit 0 ;;
      *"Neovim Conf"*)                     open_ed "$HOME/.config/nvim/init.lua"; exit 0 ;;
      *"Lock Screen"*)                     exec omarchy-lock-screen ;;
      *"Suspend"*)                         exec systemctl suspend ;;
      *"Reboot"*)                          exec systemctl reboot ;;
      *"Shutdown"*)                        exec systemctl poweroff ;;
    esac; done; }
[ "${1:-}" = "--list" ] && { printf '%s\n' "${ROOT_ITEMS[@]}"; exit 0; }
[ "${1:-}" = "--apps-list" ] && { scan_desktop_apps; exit 0; }
if [ "${1:-}" = "--apps-resolved" ]; then
  _it="$(get_active_icon_theme)"; _td=(); while IFS= read -r _d; do [ -n "$_d" ] && _td+=("$_d"); done < <(collect_icon_theme_dirs "$_it")
  scan_desktop_apps | while IFS=$'\t' read -r _nm _tm _ex _ic; do
    [ -n "$_nm" ] && printf '%s\t%s\t%s\t%s\n' "$_nm" "$_tm" "$_ex" "$(resolve_app_icon "$_ic" "${_td[@]}")"
  done
  exit 0
fi
TARGET="main"
if [[ "${1:-}" == @(--menu|-m) ]]; then
  TARGET="${2:-main}"
elif [[ "${1:-}" == @(apps|island|style|toggle|capture|setup|nixos|system|theme|walls|wallpaper|sound|audio|network|wifi|bt|bluetooth) ]]; then
  TARGET="$1"
fi
case "$TARGET" in
  theme) exec quickshell-bar compact theme ;;
  walls|wallpaper) exec quickshell-bar compact walls ;;
  sound|audio) exec quickshell-bar compact sound ;;
  network|wifi) exec quickshell-bar compact network ;;
  bt|bluetooth) exec quickshell-bar compact bt ;;
esac
if pgrep -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then pkill -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?' || true; exit 0; fi
case "$TARGET" in
  apps) menu_apps 0 || exit 0 ;; island) menu_island || main_menu ;; style) menu_style || main_menu ;;
  toggle) menu_toggle || main_menu ;; capture) menu_capture || main_menu ;; setup) menu_setup || main_menu ;;
  nixos) menu_nixos || main_menu ;; system) menu_system || main_menu ;; *) main_menu ;;
esac
