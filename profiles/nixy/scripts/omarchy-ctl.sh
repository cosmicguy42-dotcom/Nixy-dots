UID_NUM="$(id -u)"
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
HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
IND_DIR="$HOME/.local/state/omarchy/indicators"
TOG_DIR="$HOME/.local/state/omarchy/toggles"
inplace_write() { local dest="$1" dir tmp rdest=""
  dir="$(dirname "$dest")"; mkdir -p "$dir"; tmp="$(mktemp "$dir/.ctl.XXXXXX")"; cat > "$tmp"
  if [ -L "$dest" ]; then rdest="$(readlink -f "$dest" 2>/dev/null || true)"
    if [ -z "$rdest" ] || [[ "$rdest" == /nix/store/* ]] || [ ! -w "$rdest" ]; then rm -f "$dest"; fi; fi
  if [ -f "$dest" ]; then cat "$tmp" > "$dest"; rm -f "$tmp"; else chmod 0644 "$tmp"; mv -f "$tmp" "$dest"; fi; }
qs_indicators_refresh() {
  command -v quickshell >/dev/null 2>&1 && quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true; }
rofi_sub() { local from_hub="$1" prompt="$2"; shift 2
  if [ "$from_hub" -eq 0 ] && pgrep -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?' || true; exit 0; fi
  local args=(-dmenu -i -no-custom -p "$prompt"
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" -kb-accept-entry "Return,KP_Enter,Right" -kb-custom-1 "Left")
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")
  args+=("$@")
  local out="" rc=0
  out="$(rofi "${args[@]}")" || rc=$?
  if [ "$rc" -eq 10 ]; then [ "$from_hub" -eq 1 ] && exit 10; exit 0; fi
  [ "$rc" -ne 0 ] && exit 0
  printf '%s\n' "$out"; }
do_osd() { local icon="info" pct="" msg="" dur="1200" act="show"
  while [ $# -gt 0 ]; do
    case "$1" in
      -i|--icon) shift; icon="${1:-info}" ;; -p|--percent|--value) shift; pct="${1:-}" ;;
      -m|--message) shift; msg="${1:-}" ;; -d|--duration) shift; dur="${1:-1200}" ;;
      --close) act="close" ;; --state) act="state" ;; *) [ -z "$msg" ] && msg="$1" ;;
    esac; shift; done
  if [ "$act" = "close" ]; then command -v quickshell >/dev/null 2>&1 && quickshell ipc -p "$HOME/.config/quickshell" call -- osd close >/dev/null 2>&1 || true; return 0; fi
  if [ "$act" = "state" ]; then command -v quickshell >/dev/null 2>&1 && quickshell ipc -p "$HOME/.config/quickshell" call -- osd state 2>/dev/null || echo '{"visible":false}'; return 0; fi
  local payload out=""
  if [ -n "$pct" ]; then payload="$(jq -cn --arg i "$icon" --arg m "$msg" --arg v "$pct" --arg d "$dur" '{icon:$i,message:$m,value:$v,max:"100",duration:$d}')"
  else payload="$(jq -cn --arg i "$icon" --arg m "$msg" --arg d "$dur" '{icon:$i,message:$m,max:"100",duration:$d}')"; fi
  if command -v quickshell >/dev/null 2>&1; then
    if out="$(quickshell ipc -p "$HOME/.config/quickshell" call osd trigger "$payload" 2>&1)" || out="$(quickshell ipc -p "$HOME/.config/quickshell" call -- osd show "$payload" 2>&1)"; then
      [[ "$out" != *@(target not found|No running|error|Error)* ]] && return 0; fi; fi
  if command -v notify-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ ! -f "$IND_DIR/dnd" ]; then
    local na=(-u low -t "$dur" -a "NixOS OSD" -i nix-snowflake -h string:x-dunst-stack-tag:omarchy-osd)
    [[ "$pct" =~ ^[0-9]+$ ]] && na+=(-h "int:value:$pct")
    notify-send "${na[@]}" "  ${msg:-${pct:+${pct}%}${pct:-$icon}}" >/dev/null 2>&1 || true; fi; }
do_audio_volume() { wp_read() {
    local r m=0 p; r="$(wpctl get-volume "$1" 2>/dev/null || echo 'Volume: 0.00')"
    [[ "$r" == *"[MUTED]"* ]] && m=1
    p="$(awk '{for(i=1;i<=NF;i++) if($i~/^[0-9]+(\.[0-9]+)?$/){printf "%d",($i*100)+0.5;exit}}' <<<"$r")"
    printf '%s %s\n' "${p:-0}" "$m"; }
  sink_osd() { local p m ic="volume-high"; read -r p m < <(wp_read @DEFAULT_AUDIO_SINK@)
    if [ "$m" -eq 1 ] || [ "$p" -le 0 ]; then do_osd -i "volume-muted" -p 0 -m "Muted"
    else
      if [ "$p" -lt 34 ]; then ic="volume-low"; elif [ "$p" -lt 67 ]; then ic="volume-medium"; fi
      do_osd -i "$ic" -p "$p" -m "${p}%"; fi; }
  local c="${1:-status}" st
  case "$c" in
    raise|up) wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true; wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 1%+ >/dev/null 2>&1 || true; sink_osd; qs_indicators_refresh ;;
    lower|down) wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%- >/dev/null 2>&1 || true; sink_osd; qs_indicators_refresh ;;
    +[0-9]*) st="${c#+}"; st="${st%%%}"; wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true; wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ "${st}%+" >/dev/null 2>&1 || true; sink_osd; qs_indicators_refresh ;;
    -[0-9]*) st="${c#-}"; st="${st%%%}"; wpctl set-volume @DEFAULT_AUDIO_SINK@ "${st}%-" >/dev/null 2>&1 || true; sink_osd; qs_indicators_refresh ;;
    mute|mute-toggle) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle >/dev/null 2>&1 || true; sink_osd; qs_indicators_refresh ;;
    mic-mute|source-mute)
      wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle >/dev/null 2>&1 || true
      local mp mm; read -r mp mm < <(wp_read @DEFAULT_AUDIO_SOURCE@)
      if [ "$mm" -eq 1 ]; then do_osd -i "microphone-muted" -m "Microphone: Muted"; else do_osd -i "microphone" -m "Microphone: ${mp}%"; fi
      qs_indicators_refresh ;;
    status|--status)
      local p m mp mm; read -r p m < <(wp_read @DEFAULT_AUDIO_SINK@); read -r mp mm < <(wp_read @DEFAULT_AUDIO_SOURCE@)
      jq -cn --argjson v "$p" --argjson m "$([ "$m" -eq 1 ] && echo true || echo false)" --argjson mv "$mp" --argjson mm "$([ "$mm" -eq 1 ] && echo true || echo false)" '{volume:$v,muted:$m,mic_volume:$mv,mic_muted:$mm}' ;;
  esac; }
do_audio_switch() { if command -v pactl >/dev/null 2>&1; then
    local cur sj nn nd; cur="$(pactl get-default-sink 2>/dev/null || true)"; sj="$(pactl -f json list sinks 2>/dev/null || echo '[]')"
    if [ "$(jq 'length' <<<"$sj")" -gt 0 ]; then
      read -r nn nd < <(jq -r --arg c "$cur" '(to_entries|map(select(.value.name==$c))|.[0].key//-1) as $i | .[(($i+1)%length)] | [.name,(.description//.name)] | @tsv' <<<"$sj")
      if [ -n "$nn" ] && pactl set-default-sink "$nn" >/dev/null 2>&1; then do_osd -i "volume-high" -m "${nd:-$nn}"; printf '%s\n' "${nd:-$nn}"; return 0; fi; fi; fi
  local ids=() nms=() aidx=-1 idx=0 id ac nm
  while IFS=$'\t' read -r id ac nm; do [ -n "$id" ] && { ids+=("$id"); nms+=("$nm"); [ "$ac" = "1" ] && aidx="$idx"; idx=$((idx + 1)); }; done < <(
    wpctl status 2>/dev/null | awk '/^Audio/{a=1;next} a&&/^[A-Z]/{a=0} a&&/Sinks:/{s=1;next} a&&s&&/(Sources:|Filters:|Streams:|Settings)/{s=0} a&&s&&match($0,/(\*?[[:space:]]*)([0-9]+)\.[[:space:]]+([^\[]+)/,m){sub(/[[:space:]]+$/,"",m[3]);printf "%s\t%s\t%s\n",m[2],(index(m[1],"*")>0?1:0),m[3]}'
  )
  [ "${#ids[@]}" -gt 0 ] || { do_osd -i "volume-muted" -m "No audio sinks"; return 1; }
  local ni=$(( (aidx + 1) % ${#ids[@]} )); wpctl set-default "${ids[$ni]}" >/dev/null 2>&1 || true
  do_osd -i "volume-high" -m "${nms[$ni]}"; printf '%s\n' "${nms[$ni]}"; }
do_brightness() { if [ "${1:-}" = "--kbd" ]; then
    local dev cur max nxt mode="${2:-cycle}"
    dev="$(brightnessctl --list -m 2>/dev/null | awk -F',' '$2=="leds"&&$1~/(kbd|keyboard).*backlight/{print $1;exit}')"
    [ -n "$dev" ] || { do_osd -i "keyboard" -m "No keyboard backlight"; return 0; }
    read -r cur max < <(brightnessctl -d "$dev" -m 2>/dev/null | awk -F',' '{print $3,$5}'); max="${max:-1}"; [ "$max" -gt 0 ] || max=1
    case "$mode" in up) nxt=$((cur+1)); [ "$nxt" -gt "$max" ] && nxt="$max" ;; down) nxt=$((cur-1)); [ "$nxt" -lt 0 ] && nxt=0 ;; *) nxt=$(( (cur+1) % (max+1) )) ;; esac
    brightnessctl -d "$dev" set "$nxt" >/dev/null 2>&1 || true
    local kp=$(( nxt * 100 / max )); do_osd -i "keyboard" -p "$kp" -m "Keyboard: ${kp}%"; return 0; fi
  bpct() { brightnessctl --class=backlight -m 2>/dev/null | head -n 1 | awk -F',' '{gsub(/%/,"",$4);print ($4!=""?$4:0)}'; }
  local cur c="${1:-status}"; cur="$(bpct)"
  case "$c" in
    up|raise|+5%) [ "$cur" -lt 5 ] && brightnessctl --class=backlight set +1% >/dev/null 2>&1 || brightnessctl --class=backlight set +5% >/dev/null 2>&1 || true ;;
    down|lower|5%-) if [ "$cur" -le 1 ]; then brightnessctl --class=backlight set 1% >/dev/null 2>&1 || true
                    elif [ "$cur" -le 5 ]; then brightnessctl --class=backlight set 1%- >/dev/null 2>&1 || true
                    else brightnessctl --class=backlight set 5%- >/dev/null 2>&1 || true; fi ;;
    max|100%) brightnessctl --class=backlight set 100% >/dev/null 2>&1 || true ;;
    min|1%) brightnessctl --class=backlight set 1% >/dev/null 2>&1 || true ;;
    status|--status) printf '%s%%\n' "$cur"; return 0 ;;
    *) brightnessctl --class=backlight set "$c" >/dev/null 2>&1 || true ;;
  esac
  cur="$(bpct)"; do_osd -i "brightness" -p "$cur" -m "${cur}%"; }
do_toggle_idle() { mkdir -p "$IND_DIR"; local sf="$IND_DIR/stay-awake" pf="$XDG_RUNTIME_DIR/omarchy-stay-awake.pid" act=0 pid=""
  [ -f "$pf" ] && pid="$(tr -d '[:space:]' < "$pf" || true)"
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then act=1; touch "$sf"; elif [ -f "$sf" ]; then act=1; fi
  case "${1:-toggle}" in
    --status|status) if [ "$act" -eq 1 ]; then jq -cn '{active:true,text:"",tooltip:"Stay Awake: On"}'; else jq -cn '{active:false,text:"",tooltip:"Stay Awake: Off"}'; fi; return 0 ;;
    --on|on) act=0 ;; --off|off) act=1 ;;
  esac
  if [ "$act" -eq 1 ]; then
    [ -n "$pid" ] && { pkill -P "$pid" 2>/dev/null || true; kill "$pid" 2>/dev/null || true; }
    pkill -u "$UID_NUM" -f 'systemd-inhibit.*omarchy-stay-awake' 2>/dev/null || true; rm -f "$pf" "$sf"
    qs_indicators_refresh; do_osd -i "stay-awake" -m "Stay Awake: Off"
  else
    command -v systemd-inhibit >/dev/null 2>&1 && { nohup systemd-inhibit --what=idle:sleep --who="omarchy-stay-awake" --why="Stay Awake" --mode=block sleep infinity >/dev/null 2>&1 & printf '%s\n' "$!" > "$pf"; }
    touch "$sf"; qs_indicators_refresh; do_osd -i "stay-awake" -m "Stay Awake: On"; fi; }
do_toggle_nightlight() { mkdir -p "$IND_DIR"; local sf="$IND_DIR/nightlight" tk="${OMARCHY_NIGHTLIGHT_TEMP:-4000}" act=0
  [ -f "$sf" ] && act=1
  case "${1:-toggle}" in
    --status|status) if [ "$act" -eq 1 ]; then jq -cn --arg t "$tk" '{active:true,text:"󰔎",tooltip:("Nightlight: "+$t+"K")}'; else jq -cn '{active:false,text:"",tooltip:"Nightlight: Off"}'; fi; return 0 ;;
    --on|on) act=0 ;; --off|off) act=1 ;;
  esac
  if [ "$act" -eq 1 ]; then
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && pgrep -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' >/dev/null 2>&1; then
      hyprctl hyprsunset identity >/dev/null 2>&1 || pkill -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' 2>/dev/null || true
    else pkill -u "$UID_NUM" -x '\.?(hyprsunset|wlsunset)(-wrapped)?' 2>/dev/null || true; fi
    rm -f "$sf"; qs_indicators_refresh; do_osd -i "nightlight" -m "Nightlight: Off"
  else
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprsunset >/dev/null 2>&1; then
      if pgrep -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' >/dev/null 2>&1; then hyprctl hyprsunset temperature "$tk" >/dev/null 2>&1 || true; else nohup hyprsunset -t "$tk" >/dev/null 2>&1 & fi
    elif command -v wlsunset >/dev/null 2>&1; then pkill -u "$UID_NUM" -x '\.?wlsunset(-wrapped)?' 2>/dev/null || true; nohup wlsunset -t "$tk" -T "$((tk+1))" >/dev/null 2>&1 &
    elif command -v hyprsunset >/dev/null 2>&1; then pkill -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' 2>/dev/null || true; nohup hyprsunset -t "$tk" >/dev/null 2>&1 & fi
    touch "$sf"; qs_indicators_refresh; do_osd -i "nightlight" -m "Nightlight: ${tk}K"; fi; }
do_toggle_dnd() { mkdir -p "$IND_DIR"; local sf="$IND_DIR/dnd" paused=0
  if command -v dunstctl >/dev/null 2>&1 && pgrep -u "$UID_NUM" -x '\.?dunst(-wrapped)?' >/dev/null 2>&1; then
    [ "$(dunstctl is-paused 2>/dev/null || echo false)" = "true" ] && paused=1
  elif [ -f "$sf" ]; then paused=1; fi
  case "${1:-toggle}" in
    --status|status) if [ "$paused" -eq 1 ]; then touch "$sf"; jq -cn '{active:true,text:"󰂛",tooltip:"Do Not Disturb: On"}'; else rm -f "$sf"; jq -cn '{active:false,text:"",tooltip:"Do Not Disturb: Off"}'; fi; return 0 ;;
    --on|on) paused=0 ;; --off|off) paused=1 ;;
  esac
  if [ "$paused" -eq 1 ]; then
    rm -f "$sf"; command -v dunstctl >/dev/null 2>&1 && dunstctl set-paused false >/dev/null 2>&1 || true
    qs_indicators_refresh; do_osd -i "dnd" -m "Do Not Disturb: Off"
  else
    touch "$sf"; command -v dunstctl >/dev/null 2>&1 && dunstctl set-paused true >/dev/null 2>&1 || true
    qs_indicators_refresh; do_osd -i "dnd" -m "Do Not Disturb: On"; fi; }
do_toggle_gaps() { mkdir -p "$TOG_DIR"; local sf="$TOG_DIR/no-gaps"
  [ "${1:-}" = "--status" ] && { [ -f "$sf" ] && echo "no-gaps" || echo "normal"; return 0; }
  if [ "${1:-}" = "--off" ] || { [ "${1:-toggle}" = "toggle" ] && [ -f "$sf" ]; }; then
    rm -f "$sf"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl --batch "keyword general:gaps_in 3; keyword general:gaps_out 6; keyword general:border_size 2" >/dev/null 2>&1 || mmsg dispatch reload_config >/dev/null 2>&1 || true
    do_osd -i "gaps" -m "Gaps: Restored"
  else
    touch "$sf"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl --batch "keyword general:gaps_in 0; keyword general:gaps_out 0; keyword general:border_size 0" >/dev/null 2>&1 || mmsg dispatch set_gaps,0 >/dev/null 2>&1 || true
    do_osd -i "gaps" -m "Zen Mode: No Gaps"; fi; }
do_window_pop() { if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    local wj addr pf pinned tag; mkdir -p "$XDG_RUNTIME_DIR/omarchy"
    wj="$(hyprctl activewindow -j 2>/dev/null || echo '{}')"; addr="$(jq -r '.address // empty' <<<"$wj")"; [ -n "$addr" ] || return 0
    pf="$XDG_RUNTIME_DIR/omarchy/pop-$addr"; pinned="$(jq -r '.pinned // false' <<<"$wj")"; tag="$(jq -r '(.tags//[])|index("pop")!=null' <<<"$wj")"
    if [ -f "$pf" ] || [ "$pinned" = "true" ] || [ "$tag" = "true" ]; then
      [ "$pinned" = "true" ] && hyprctl dispatch pin "address:$addr" >/dev/null 2>&1 || true
      hyprctl dispatch tagwindow -- "-pop" "address:$addr" >/dev/null 2>&1 || true
      if [ -f "$pf" ] && [ "$(jq -r '.floating' "$pf")" = "true" ]; then
        hyprctl --batch "$(jq -r --arg a "$addr" '"dispatch resizewindowpixel exact \(.w) \(.h),address:\($a); dispatch movewindowpixel exact \(.x) \(.y),address:\($a)"' "$pf")" >/dev/null 2>&1 || true
      elif [ "$(jq -r '.floating // false' <<<"$wj")" = "true" ]; then hyprctl dispatch togglefloating "address:$addr" >/dev/null 2>&1 || true; fi
      rm -f "$pf"; do_osd -i "gaps" -m "Window: Docked"
    else
      jq -cn --argjson f "$(jq '.floating//false' <<<"$wj")" --argjson x "$(jq '.at[0]//100' <<<"$wj")" --argjson y "$(jq '.at[1]//100' <<<"$wj")" --argjson w "$(jq '.size[0]//900' <<<"$wj")" --argjson h "$(jq '.size[1]//600' <<<"$wj")" '{floating:$f,x:$x,y:$y,w:$w,h:$h}' > "$pf"
      [ "$(jq -r '.floating//false' <<<"$wj")" = "false" ] && hyprctl dispatch togglefloating "address:$addr" >/dev/null 2>&1 || true
      hyprctl --batch "dispatch resizewindowpixel exact 1100 720,address:$addr; dispatch centerwindow; dispatch pin address:$addr; dispatch tagwindow +pop address:$addr" >/dev/null 2>&1 || true
      do_osd -i "gaps" -m "Window: Popped & Pinned"; fi
  elif pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
    mmsg dispatch togglefloating >/dev/null 2>&1 || true; mmsg dispatch centerwin >/dev/null 2>&1 || true; fi; }
do_bar_toggle() { mkdir -p "$HOME/.config/omarchy/state" "$TOG_DIR"
  local sf="$HOME/.config/omarchy/state/active-bar" bf="$TOG_DIR/bar-off" cur="quickshell"
  if pgrep -u "$UID_NUM" -x '\.?waybar(-wrapped)?' >/dev/null 2>&1; then cur="waybar"
  elif [ -f "$sf" ] && ! quickshell-bar status >/dev/null 2>&1; then cur="$(tr -d '[:space:]' < "$sf")"; fi
  case "${1:-toggle}" in
    status) echo "$cur" ;;
    quickshell) rm -f "$bf"; pkill -u "$UID_NUM" -x '\.?waybar(-wrapped)?' 2>/dev/null || true; quickshell-bar start >/dev/null 2>&1 || true; printf 'quickshell\n' > "$sf"; do_osd -i "gaps" -m "Status Bar: Quickshell"; echo "quickshell" ;;
    waybar) rm -f "$bf"; quickshell-bar stop >/dev/null 2>&1 || true; pkill -u "$UID_NUM" -x '\.?waybar(-wrapped)?' 2>/dev/null || true; nohup waybar >/dev/null 2>&1 & printf 'waybar\n' > "$sf"; do_osd -i "gaps" -m "Status Bar: Waybar"; echo "waybar" ;;
    toggle) if [ "$cur" = "waybar" ]; then do_bar_toggle quickshell; else do_bar_toggle waybar; fi ;;
    visibility|hide|show)
      local m="$1"; [ "$m" = "visibility" ] && { [ -f "$bf" ] && m="show" || m="hide"; }
      if [ "$m" = "hide" ]; then
        touch "$bf"; [ "$cur" = "waybar" ] && pkill -USR1 -u "$UID_NUM" -x '\.?waybar(-wrapped)?' 2>/dev/null || quickshell ipc -p "$HOME/.config/quickshell" call bar setVisible "false" >/dev/null 2>&1 || quickshell-bar stop >/dev/null 2>&1 || true; echo "hidden"
      else
        rm -f "$bf"; [ "$cur" = "waybar" ] && { pgrep -u "$UID_NUM" -x '\.?waybar(-wrapped)?' >/dev/null 2>&1 && pkill -USR1 -u "$UID_NUM" -x '\.?waybar(-wrapped)?' || nohup waybar >/dev/null 2>&1 & } || quickshell ipc -p "$HOME/.config/quickshell" call bar setVisible "true" >/dev/null 2>&1 || quickshell-bar start >/dev/null 2>&1 || true; echo "visible"
      fi ;;
  esac; }
do_font() {
  local kc="$HOME/.config/kitty/kitty.conf" fc="$HOME/.config/fontconfig/fonts.conf" ft="$HOME/.config/foot/foot.ini"
  cur_f() { local f=""; [ -f "$kc" ] && f="$(awk '/^font_family[[:space:]]+/{sub(/^font_family[[:space:]]+/,"");print;exit}' "$kc")"; printf '%s\n' "${f:-JetBrainsMono Nerd Font}"; }
  lst_f() { { fc-list :spacing=100 family 2>/dev/null || true; fc-list :spacing=90 family 2>/dev/null || true; } | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | awk 'NF>0&&$0!~/(Emoji|Symbols|omarchy|Nil|Cursor|Unifont|Braille|Dingbats|Math)/' | sort -u; }
  case "${1:-current}" in
    current) cur_f ;; list) lst_f ;;
    set)
      local fam="${2:-}"; [ -n "$fam" ] || exit 1
      printf '<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">\n<fontconfig>\n  <match target="pattern"><test qual="any" name="family"><string>monospace</string></test><edit name="family" mode="prepend_first" binding="strong"><string>%s</string><string>Symbols Nerd Font Mono</string><string>Noto Color Emoji</string></edit></match>\n</fontconfig>\n' "$fam" | inplace_write "$fc"
      fc-cache -f >/dev/null 2>&1 || true
      [ -f "$kc" ] && { sed "s|^font_family[[:space:]].*|font_family      ${fam}|" "$kc" | inplace_write "$kc"; pkill -USR1 -u "$UID_NUM" -x '\.?kitty(-wrapped)?' 2>/dev/null || true; }
      [ -f "$ft" ] && sed "s|^font=.*|font=${fam}:size=12, Symbols Nerd Font Mono:size=12|" "$ft" | inplace_write "$ft"
      quickshell-bar status >/dev/null 2>&1 && { nohup quickshell-bar restart >/dev/null 2>&1 & } || true
      do_osd -i "font" -m "Font: ${fam}"; printf '%s\n' "$fam" ;;
    menu)
      local fh=0 cur fams=() entries=() f sh sel=0 i=0 idx; [ "${2:-}" = "--from-hub" ] && fh=1; cur="$(cur_f)"
      while IFS= read -r f; do
        [ -n "$f" ] || continue; fams+=("$f"); sh="$f"; [ "${#sh}" -gt 18 ] && sh="${sh:0:17}…"
        if [ "$f" = "$cur" ]; then entries+=("●  $sh"); sel="$i"; else entries+=("   $sh"); fi; i=$((i+1))
      done < <(lst_f)
      idx="$(printf '%s\n' "${entries[@]}" | rofi_sub "$fh" "  Font" -format "i" -selected-row "$sel")"
      [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#fams[@]}" ] && do_font set "${fams[$idx]}" ;;
  esac; }
do_powerprofile() {
  mkdir -p "$HOME/.local/state/omarchy"; local sf="$HOME/.local/state/omarchy/power-profile" profs=(power-saver balanced performance)
  det() { if [ -f "$sf" ]; then tr -d '[:space:]' < "$sf"; return; fi
    local e=""; [ -r /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference ] && e="$(tr -d '[:space:]' < /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference)"
    case "$e" in power) echo power-saver ;; performance) echo performance ;; *) echo balanced ;; esac; }
  lbl() { case "$1" in power-saver) echo "Power Saver" ;; performance) echo "Performance" ;; *) echo "Balanced" ;; esac; }
  ico() { case "$1" in power-saver) echo "󰌪" ;; performance) echo "󰓅" ;; *) echo "󰊚" ;; esac; }
  app() {
    local t="$1" epp="balance_performance" f; [ "$t" = "power-saver" ] && epp="power"; [ "$t" = "performance" ] && epp="performance"
    command -v powerprofilesctl >/dev/null 2>&1 && powerprofilesctl set "$t" >/dev/null 2>&1 || true
    for f in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do [ -w "$f" ] && printf '%s' "$epp" > "$f" 2>/dev/null || true; done
    if command -v tlp >/dev/null 2>&1 && command -v sudo >/dev/null 2>&1; then
      case "$t" in power-saver) sudo -n tlp bat ;; performance) sudo -n tlp ac ;; *) sudo -n tlp start ;; esac >/dev/null 2>&1 || true; fi
    printf '%s\n' "$t" > "$sf"; do_osd -i "power-profile-$t" -m "Power: $(lbl "$t")"; echo "$t"; }
  case "${1:-status}" in
    list) printf '%s\n' "${profs[@]}" ;; current) det ;; set) app "${2:-balanced}" ;;
    cycle) local c; c="$(det)"; case "$c" in power-saver) app balanced ;; balanced) app performance ;; *) app power-saver ;; esac ;;
    status|--status) local c; c="$(det)"; jq -cn --arg p "$c" --arg t "$(ico "$c")" --arg tt "Power Profile: $(lbl "$c")" '{profile:$p,text:$t,tooltip:$tt}' ;;
    menu)
      local fh=0 cur lines=() sel=0 i ch; [ "${2:-}" = "--from-hub" ] && fh=1; cur="$(det)"
      for i in "${!profs[@]}"; do local p="${profs[$i]}"; [ "$p" = "$cur" ] && { lines+=("●  $(ico "$p")  $(lbl "$p")"); sel="$i"; } || lines+=("   $(ico "$p")  $(lbl "$p")"); done
      ch="$(printf '%s\n' "${lines[@]}" | rofi_sub "$fh" "  Power" -selected-row "$sel")"
      case "$ch" in *"Power Saver"*) app power-saver ;; *"Performance"*) app performance ;; *"Balanced"*) app balanced ;; esac ;;
  esac; }
do_monitor_scale() { local scales=(1 1.2 1.25 1.5 1.75 2)
  gsc() {
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then hyprctl monitors -j 2>/dev/null | jq -r '(map(select(.focused))[0]//.[0])|"\(.name)\t\(.scale//1)"'
    elif command -v wlr-randr >/dev/null 2>&1; then wlr-randr --json 2>/dev/null | jq -r '.[0]|"\(.name)\t\(.scale//1)"' || printf 'eDP-1\t1.2\n'
    else printf 'eDP-1\t1.2\n'; fi; }
  asc() { local t="$1" m _s; IFS=$'\t' read -r m _s < <(gsc); [ -n "$m" ] || m="eDP-1"
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl keyword monitor "${m},preferred,auto,${t}" >/dev/null 2>&1 || wlr-randr --output "$m" --scale "$t" >/dev/null 2>&1 || true
    do_osd -i "brightness" -m "Scale (${m}): ${t}x"; echo "$t"; }
  case "${1:-current}" in
    current) gsc | cut -f2 ;; set) asc "${2:-1.2}" ;;
    up|down)
      local _m cur idx=0 i d bd=999 dir=1; [ "$1" = "down" ] && dir=-1; IFS=$'\t' read -r _m cur < <(gsc)
      for i in "${!scales[@]}"; do d="$(awk -v a="$cur" -v b="${scales[$i]}" 'BEGIN{d=a-b;print(d<0?-d:d)}')"; awk -v d="$d" -v b="$bd" 'BEGIN{exit!(d<b)}' && { bd="$d"; idx="$i"; }; done
      local ni=$((idx + dir)); [ "$ni" -lt 0 ] && ni=0; [ "$ni" -ge "${#scales[@]}" ] && ni=$((${#scales[@]}-1)); asc "${scales[$ni]}" ;;
    menu)
      local fh=0 _m cur lines=() sel=0 i ch; [ "${2:-}" = "--from-hub" ] && fh=1; IFS=$'\t' read -r _m cur < <(gsc); cur="$(awk -v s="$cur" 'BEGIN{printf "%g",s+0}')"
      for i in "${!scales[@]}"; do [ "${scales[$i]}" = "$cur" ] && { lines+=("●  ${scales[$i]}x"); sel="$i"; } || lines+=("   ${scales[$i]}x"); done
      ch="$(printf '%s\n' "${lines[@]}" | rofi_sub "$fh" "  Scale" -selected-row "$sel")"
      ch="${ch#●  }"; ch="${ch#   }"; ch="${ch%x}"; [ -n "$ch" ] && asc "$ch" ;;
  esac; }
await_menu_clear() { local had="${OMARCHY_FROM_MENU:-0}" i=0
  while pgrep -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 && [ "$i" -lt 50 ]; do
    had=1; sleep 0.02; i=$((i + 1)); done
  if [ "$had" = "1" ]; then sleep 0.35; fi; }
do_screenshot() { await_menu_clear
  local dir="${OMARCHY_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}" mode="${1:-smart}" fpid="" geom="" file
  mkdir -p "$dir"; file="$dir/Screenshot-$(date +'%Y-%m-%d_%H-%M-%S').png"
  trap '[ -n "${fpid:-}" ] && kill "$fpid" 2>/dev/null || true' EXIT
  case "$mode" in
    smart|region)
      command -v hyprpicker >/dev/null 2>&1 && { hyprpicker -r -z >/dev/null 2>&1 & fpid="$!"; sleep 0.1; }
      if [ "$mode" = "smart" ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        local ws; ws="$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id//empty' || true)"
        geom="$( ( [ -n "$ws" ] && hyprctl clients -j 2>/dev/null | jq -r --argjson w "$ws" '.[]|select(.mapped and (.hidden|not) and .workspace.id==$w)|"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"' || true ) | slurp 2>/dev/null )" || exit 0
      else geom="$(slurp 2>/dev/null)" || exit 0; fi
      [ -n "$geom" ] || exit 0
      if [ "${2:-}" != "--raw" ] && command -v satty >/dev/null 2>&1; then grim -g "$geom" - | satty --filename - --output-filename "$file" --copy-command wl-copy; exit 0; fi
      grim -g "$geom" "$file" ;;
    window)
      if pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then geom="$(mmsg get focusing-client 2>/dev/null | jq -r 'if .x!=null then "\(.x),\(.y) \(.width)x\(.height)" else empty end' || true)"
      elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then geom="$(hyprctl activewindow -j 2>/dev/null | jq -r 'if .at then "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])" else empty end' || true)"; fi
      if [ -n "$geom" ]; then grim -g "$geom" "$file"; else grim "$file"; fi ;;
    *) grim "$file" ;;
  esac
  [ -f "$file" ] && { wl-copy < "$file" || true; notify-send -u low -t 3000 -a "NixOS Capture" -i "$file" -h string:x-dunst-stack-tag:omarchy-screenshot "  Screenshot Saved" "$(basename "$file")" >/dev/null 2>&1 || true; echo "$file"; }; }
do_screenrecord() {
  local dir="${OMARCHY_SCREENRECORD_DIR:-$HOME/Videos/Screencasts}" sf="$HOME/.cache/omarchy-recording-file" mf="$XDG_RUNTIME_DIR/omarchy-rec-modules"
  mkdir -p "$dir" "$HOME/.cache"
  clean_mods() { [ -f "$mf" ] && command -v pactl >/dev/null 2>&1 && while IFS= read -r m; do [ -n "$m" ] && pactl unload-module "$m" >/dev/null 2>&1 || true; done < <(tac "$mf" 2>/dev/null || cat "$mf"); rm -f "$mf"; }
  is_rec() { pgrep -u "$UID_NUM" -x '\.?(wf-recorder|wl-screenrec)(-wrapped)?' >/dev/null 2>&1; }
  if [[ "${1:-}" == @(--status|status) ]]; then if is_rec; then jq -cn '{active:true,text:"󰻂",tooltip:"Screen Recording Active"}'; else jq -cn '{active:false,text:"",tooltip:""}'; fi; return 0; fi
  if [[ "${1:-}" == @(--stop|stop) ]] || is_rec; then
    if is_rec; then
      pkill -INT -u "$UID_NUM" -x '\.?(wf-recorder|wl-screenrec)(-wrapped)?' 2>/dev/null || true; sleep 0.2; clean_mods
      local lf=""; [ -f "$sf" ] && lf="$(cat "$sf" || true)"; rm -f "$sf"; qs_indicators_refresh
      notify-send -u low -t 3500 -a "NixOS Capture" -i nix-snowflake -h string:x-dunst-stack-tag:omarchy-record "  Recording Stopped" "${lf:-Saved}" >/dev/null 2>&1 || true
    fi; return 0; fi
  local fs=0 da=0 ma=0 geom="" adev="" out
  while [ $# -gt 0 ]; do case "$1" in full|fullscreen|--fullscreen|-f) fs=1 ;; desktop-audio|--with-desktop-audio) da=1 ;; both-audio|--with-microphone-audio|--with-audio) da=1; ma=1 ;; esac; shift; done
  await_menu_clear
  [ "$fs" -eq 0 ] && { geom="$(slurp 2>/dev/null)" || exit 0; [ -n "$geom" ] || exit 0; }
  clean_mods
  if [ "$da" -eq 1 ] && command -v pactl >/dev/null 2>&1; then
    local ds dsr; ds="$(pactl get-default-sink 2>/dev/null || true)"; dsr="$(pactl get-default-source 2>/dev/null || true)"
    if [ "$ma" -eq 1 ] && [ -n "$ds" ] && [ -n "$dsr" ]; then
      printf '%s\n' "$(pactl load-module module-null-sink sink_name=omarchy_rec_mix 2>/dev/null || true)" "$(pactl load-module module-loopback source="${ds}.monitor" sink=omarchy_rec_mix latency_msec=20 2>/dev/null || true)" "$(pactl load-module module-loopback source="$dsr" sink=omarchy_rec_mix latency_msec=20 2>/dev/null || true)" | awk 'NF>0' > "$mf"
      adev="omarchy_rec_mix.monitor"
    elif [ -n "$ds" ]; then adev="${ds}.monitor"; fi; fi
  out="$dir/Screencast-$(date +'%Y-%m-%d_%H-%M-%S').mp4"; printf '%s\n' "$out" > "$sf"
  local ra=(-f "$out"); [ -n "$geom" ] && ra+=(-g "$geom")
  if command -v wf-recorder >/dev/null 2>&1; then [ -n "$adev" ] && ra+=("--audio=$adev"); nohup wf-recorder "${ra[@]}" >/dev/null 2>&1 &
  elif command -v wl-screenrec >/dev/null 2>&1; then [ -n "$adev" ] && ra+=(--audio --audio-device "$adev"); nohup wl-screenrec "${ra[@]}" >/dev/null 2>&1 &
  else clean_mods; rm -f "$sf"; exit 1; fi
  sleep 0.15; qs_indicators_refresh; do_osd -i "recording" -m "Recording Started"; }
do_scan_region() { await_menu_clear
  local mode="$1" bin="$2" label="$3" fpid="" geom txt=""
  command -v "$bin" >/dev/null 2>&1 || { notify-send -u normal -i nix-snowflake "  $label" "$bin is not installed" >/dev/null 2>&1 || true; exit 1; }
  trap '[ -n "${fpid:-}" ] && kill "$fpid" 2>/dev/null || true' EXIT
  command -v hyprpicker >/dev/null 2>&1 && { hyprpicker -r -z >/dev/null 2>&1 & fpid="$!"; sleep 0.1; }
  geom="$(slurp 2>/dev/null)" || exit 0; [ -n "$geom" ] || exit 0
  if [ "$mode" = "ocr" ]; then txt="$(grim -g "$geom" - | tesseract stdin stdout -l "${OMARCHY_OCR_LANGS:-eng}" --psm 6 2>/dev/null | sed 's/[[:space:]]*$//')"
  else txt="$(grim -g "$geom" - | zbarimg -q --raw -Sdisable -Sqrcode.enable - 2>/dev/null || true)"; fi
  [ -n "$txt" ] || { do_osd -i "info" -m "$label: Nothing detected"; exit 0; }
  printf '%s' "$txt" | wl-copy
  notify-send -u low -t 2800 -i nix-snowflake "  $label Copied" "$(tr '\n' ' ' <<<"$txt" | cut -c1-80)" >/dev/null 2>&1 || true; }
do_clipboard() { local fh=0; [ "${1:-}" = "--from-hub" ] && { fh=1; shift; }
  [[ "${1:-}" == @(--wipe|wipe) ]] && { cliphist wipe; do_osd -i "info" -m "Clipboard Cleared"; return 0; }
  local items ch; items="$(cliphist list 2>/dev/null || true)"
  [ -n "$items" ] || { do_osd -i "info" -m "Clipboard Empty"; [ "$fh" -eq 1 ] && exit 10; return 0; }
  ch="$(printf '%s\n' "$items" | rofi_sub "$fh" "  Clipboard" -theme-str 'window { width: 420px; } listview { lines: 8; }')"
  [ -n "$ch" ] && printf '%s' "$ch" | cliphist decode | wl-copy; }
do_emoji() { local fh=0; [ "${1:-}" = "--from-hub" ] && { fh=1; shift; }
  local cat='😀 grin happy\n😂 joy tears\n🥰 love hearts\n😎 cool chill\n🤔 thinking\n🫡 salute\n🤯 mind blown\n🥳 party\n😭 crying\n💀 skull\n🤖 robot ai\n❤️ red heart\n✨ sparkles\n🔥 fire lit\n⚡ zap fast\n🌈 rainbow\n🌙 moon dark\n☀️ sun light\n🌊 wave\n❄️ snowflake\n☕ coffee\n👍 thumbs up\n👏 clap\n🙏 thanks\n🚀 rocket\n🎉 congrats\n💻 laptop dev\n🔋 battery\n🔒 lock\n🛠️ tools\n⚙️ settings\n📦 nix package\n📝 note nvim\n✅ check ok\n❌ cross fail\n⚠️ warning\n nixos flake\n🦀 rust\n🐍 python\n🐱 kitty'
  [ "${1:-}" = "--list" ] && { printf '%b\n' "$cat"; return 0; }
  [ "$fh" -eq 0 ] && command -v rofimoji >/dev/null 2>&1 && exec rofimoji --action copy
  local ch g; ch="$(printf '%b\n' "$cat" | rofi_sub "$fh" "  Emoji")"; [ -n "$ch" ] || return 0
  g="${ch%% *}"; printf '%s' "$g" | wl-copy; do_osd -i "info" -m "Copied $g"; }
do_keybinds() { local mode="auto" pr=0 fh=0 a wm="MangoWC" ent ch
  for a in "$@"; do case "$a" in --hypr) mode="hypr" ;; --mango) mode="mango" ;; --list) pr=1 ;; --from-hub) fh=1 ;; esac; done
  if [ "$mode" = "hypr" ] || { [ "$mode" = "auto" ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; }; then
    wm="Hyprland"
    ent="$(awk -F'=' '/^[[:space:]]*bind[a-z]*[[:space:]]*=/{r=substr($0,index($0,"=")+1);n=split(r,p,",");if(n>=3){m=p[1];k=p[2];d=p[3];a="";for(i=4;i<=n;i++)a=a(i>4?",":"")p[i];gsub(/\$mainMod|\$mod/,"SUPER",m);gsub(/^[[:space:]]+|[[:space:]]+$/,"",m);gsub(/^[[:space:]]+|[[:space:]]+$/,"",k);gsub(/^[[:space:]]+|[[:space:]]+$/,"",d);gsub(/^[[:space:]]+|[[:space:]]+$/,"",a);printf "%-26s  →  %s\n",(m!=""?m" + "k:k),(a!=""?d" "a:d)}}' "$HOME/.config/hypr/hyprland.conf")"
  else
    ent="$(awk '/^bind[a-z]*=/{l=substr($0,index($0,"=")+1);n=split(l,p,",");if(n>=3){a="";for(i=4;i<=n;i++)a=a(i>4?",":"")p[i];printf "%-26s  →  %s\n",(p[1]=="NONE"||p[1]==""?p[2]:p[1]" + "p[2]),(a!=""?p[3]": "a:p[3])}}' "$HOME/.config/mango/config.conf")"; fi
  [ "$pr" -eq 1 ] && { printf '%s\n' "$ent"; return 0; }
  ch="$(printf '%s\n' "$ent" | rofi_sub "$fh" "  $wm Keybinds" -theme-str 'window { width: 460px; } listview { lines: 12; }')"
  [ -n "$ch" ] && printf '%s' "${ch%%  →*}" | wl-copy || true; }
do_webapp() { local adir="$HOME/.local/share/applications" idir="$HOME/.local/share/icons/omarchy-webapps"
  mkdir -p "$adir" "$idir"
  case "${1:-help}" in
    launch)
      local u="${2:-}" b=""; [ -n "$u" ] || exit 1
      for c in helium chromium brave google-chrome-stable vivaldi; do command -v "$c" >/dev/null 2>&1 && { b="$c"; break; }; done
      if [ -n "$b" ]; then nohup "$b" --app="$u" >/dev/null 2>&1 & else nohup librewolf --new-window "$u" >/dev/null 2>&1 & fi ;;
    install)
      local nm="${2:-}" u="${3:-}" ic="${4:-}" sl iv="web-browser"
      [ -n "$nm" ] || nm="$(rofi -theme "$HUB_RASI" -dmenu -p "  App Name" -theme-str 'listview{lines:0;}' </dev/null)" || exit 0
      [ -n "$u" ] || u="$(rofi -theme "$HUB_RASI" -dmenu -p "  App URL" -theme-str 'listview{lines:0;}' </dev/null)" || exit 0
      [[ "$u" == http*://* ]] || u="https://$u"
      sl="$(printf '%s' "$nm" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g;s/^-+|-+$//g')"; [ -n "$sl" ] || sl="webapp"
      local idest="$idir/$sl.png" dom; dom="$(sed -E 's|^https?://([^/]+).*|\1|' <<<"$u")"
      if [ -n "$ic" ] && [ -f "$ic" ]; then cp -f "$ic" "$idest"; iv="$idest"
      elif command -v curl >/dev/null 2>&1 && curl -fsSL --max-time 6 "${ic:-https://www.google.com/s2/favicons?domain=${dom}&sz=128}" -o "$idest" 2>/dev/null && [ -s "$idest" ]; then iv="$idest"; else rm -f "$idest"; fi
      printf "[Desktop Entry]\nVersion=1.0\nName=%s\nExec=sh -c 'export PATH=\"$HOME/.local/bin:$PATH\"; exec omarchy-webapp launch \"%s\"'\nTerminal=false\nType=Application\nIcon=%s\nCategories=Network;WebBrowser;\nX-Omarchy-WebApp=true\n" "$nm" "$u" "$iv" > "$adir/omarchy-webapp-$sl.desktop"
      do_osd -i "info" -m "Installed WebApp: $nm" ;;
    list) for f in "$adir"/omarchy-webapp-*.desktop; do [ -f "$f" ] && printf '%s\t%s\n' "$(awk -F'=' '/^Name=/{print substr($0,6);exit}' "$f")" "$f"; done ;;
    remove)
      shift; local fh=0; [ "${1:-}" = "--from-hub" ] && { fh=1; shift; }
      if [ -n "${1:-}" ]; then local sl; sl="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g;s/^-+|-+$//g')"; rm -f "$adir/omarchy-webapp-$sl.desktop" "$idir/$sl.png"; return 0; fi
      local nms=() fls=() n f idx
      while IFS=$'\t' read -r n f; do [ -n "$f" ] && { nms+=("$n"); fls+=("$f"); }; done < <(do_webapp list)
      [ "${#fls[@]}" -gt 0 ] || { do_osd -i "info" -m "No custom WebApps installed"; [ "$fh" -eq 1 ] && exit 10; return 0; }
      idx="$(printf '%s\n' "${nms[@]}" | rofi_sub "$fh" "  Remove WebApp" -format "i")"
      [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#fls[@]}" ] && { rm -f "${fls[$idx]}"; do_osd -i "info" -m "Removed: ${nms[$idx]}"; } ;;
  esac; }
do_nixos() { local fdir="/etc/nixos" prof="nixy" pfile="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/active-profile"
  [ -f "$pfile" ] && prof="$(tr -d '[:space:]' < "$pfile")"
  [[ "$prof" == @(nixy|maxy) ]] || prof="nixy"
  if [ ! -f "$fdir/flake.nix" ]; then
    if [ -f "$HOME/.dotfiles/flake.nix" ]; then fdir="$HOME/.dotfiles"; else fdir="$HOME/nixy_dots"; fi; fi
  tui() { nohup kitty --class floating-tui -T "  NixOS — $1" sh -c "printf '\033[1;36m  NixOS · %s (%s#%s)\033[0m\n\n' '$1' '${fdir}' '${prof}'; $2 && printf '\n\033[1;32m✓ Done.\033[0m\n' || printf '\n\033[1;31m✗ Failed.\033[0m\n'; printf 'Press Enter to close...'; IFS= read -r _" >/dev/null 2>&1 & }
  case "${1:-menu}" in
    rebuild|switch) tui "Rebuild Switch" "sudo nixos-rebuild switch --flake \"${fdir}#${prof}\"" ;;
    update|upgrade) tui "Flake Update" "nix flake update --flake \"${fdir}\" && sudo nixos-rebuild switch --flake \"${fdir}#${prof}\"" ;;
    rollback)       tui "Rollback" "sudo nixos-rebuild switch --rollback" ;;
    gc|clean)       tui "Garbage Collect" "nix-collect-garbage -d" ;;
    generations|list) tui "Generations" "nixos-rebuild list-generations" ;;
    menu)
      local fh=0 ch; [ "${2:-}" = "--from-hub" ] && fh=1
      ch="$(printf '%s\n' "  Rebuild" "󰚰  Update" "󰕌  Rollback" "󰃢  Clean Store" "󰋚  Generations" "  Packages" "  Edit Flake" | rofi_sub "$fh" "  NixOS")"
      case "$ch" in
        *"Rebuild"*) do_nixos rebuild ;; *"Update"*) do_nixos update ;; *"Rollback"*) do_nixos rollback ;;
        *"Clean"*) do_nixos gc ;; *"Generations"*) do_nixos generations ;;
        *"Packages"*) nohup kitty -e nvim "$(if [ -f "$fdir/home.nix" ]; then echo "$fdir/home.nix"; else echo "$fdir/flake.nix"; fi)" >/dev/null 2>&1 & ;;
        *"Edit Flake"*) nohup kitty -e nvim "$fdir/flake.nix" >/dev/null 2>&1 & ;;
      esac ;;
  esac; }
TOOL="${0##*/}"
[ "$TOOL" = "omarchy-ctl" ] && { TOOL="${1:-}"; shift || true; }
case "$TOOL" in
  swww)                      exec awww "$@" ;;
  swww-daemon)               exec awww-daemon "$@" ;;
  set-theme)                 case "${1:-}" in -m|--menu|menu) exec omarchy-theme menu ;; -l|--list|list) shift; exec omarchy-theme list "$@" ;; -c|--current|current) shift; exec omarchy-theme current "$@" ;; "") exec omarchy-theme set tokyo-night ;; *) exec omarchy-theme set "$@" ;; esac ;;
  omarchy-matugen)           exec omarchy-theme matugen "$@" ;;
  cycle-wallpaper)           if [ "${1:-}" = "--restore" ]; then exec omarchy-wallpaper restore; else exec omarchy-wallpaper "${1:-next}"; fi ;;
  omarchy-wallpaper-picker)  exec omarchy-wallpaper menu "$@" ;;
  omarchy-osd)               do_osd "$@" ;;
  omarchy-audio-volume)      do_audio_volume "$@" ;;
  omarchy-audio-switch)      do_audio_switch "$@" ;;
  omarchy-brightness)        do_brightness "$@" ;;
  omarchy-toggle-idle)       do_toggle_idle "$@" ;;
  omarchy-toggle-nightlight) do_toggle_nightlight "$@" ;;
  omarchy-toggle-dnd)        do_toggle_dnd "$@" ;;
  omarchy-toggle-gaps)       do_toggle_gaps "$@" ;;
  omarchy-window-pop)        do_window_pop ;;
  omarchy-bar-toggle)        do_bar_toggle "$@" ;;
  omarchy-font)              do_font "$@" ;;
  omarchy-powerprofile)      do_powerprofile "$@" ;;
  omarchy-monitor-scale)     do_monitor_scale "$@" ;;
  omarchy-screenshot)        do_screenshot "$@" ;;
  omarchy-screenrecord)      do_screenrecord "$@" ;;
  omarchy-ocr)               do_scan_region ocr tesseract "OCR" ;;
  omarchy-qr)                do_scan_region qr zbarimg "QR" ;;
  omarchy-clipboard)         do_clipboard "$@" ;;
  omarchy-emoji)             do_emoji "$@" ;;
  omarchy-keybinds)          do_keybinds "$@" ;;
  omarchy-webapp)            do_webapp "$@" ;;
  omarchy-nixos)             do_nixos "$@" ;;
  omarchy-lock)              [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && hyprctl switchxkblayout all 0 >/dev/null 2>&1 || true; pidof hyprlock >/dev/null 2>&1 || exec hyprlock ;;
  omarchy-about)             exec omarchy-launch-or-focus "About NixOS" kitty --class floating-tui -T "About NixOS" sh -c 'clear; echo ""; fastfetch 2>/dev/null || uname -a; printf "\n  Press Enter to close..."; IFS= read -r _' ;;
  omarchy-launch-or-focus)
    pat="${1:-}"; shift; [ $# -gt 0 ] || set -- "$pat"
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
      addr="$(hyprctl clients -j 2>/dev/null | jq -r --arg p "$pat" 'map(select(((.class//"")|test($p;"i")) or ((.title//"")|test($p;"i"))))[0].address//empty' || true)"
      [ -n "$addr" ] && { hyprctl dispatch focuswindow "address:$addr" >/dev/null 2>&1 || true; exit 0; }; fi
    nohup "$@" >/dev/null 2>&1 & ;;
  omarchy-cmd-terminal-cwd)
    wpid=""
    if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then wpid="$(hyprctl activewindow -j 2>/dev/null | jq -r '.pid//empty' || true)"
    elif pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then wpid="$(mmsg get focusing-client 2>/dev/null | jq -r '.pid//empty' || true)"; fi
    if [ -n "$wpid" ] && [ -d "/proc/$wpid" ]; then
      for ch in $(cat "/proc/$wpid/task/"*/children 2>/dev/null || true); do
        for gc in $(cat "/proc/$ch/task/"*/children 2>/dev/null || true) "$ch"; do
          d="$(readlink -f "/proc/$gc/cwd" 2>/dev/null || true)"
          [ -n "$d" ] && [ -d "$d" ] && { printf '%s\n' "$d"; exit 0; }; done; done; fi
    printf '%s\n' "$HOME" ;;
  *) echo "omarchy-ctl: unknown command '$TOOL'" >&2; exit 1 ;;
esac
