OMARCHY_DIR="${OMARCHY_CONFIG_DIR:-$HOME/.config/omarchy}"
CUR_DIR="$HOME/.config/current-theme"
THUMB_DIR="$HOME/.cache/wallpaper-thumbs"
THUMB_INDEX="$THUMB_DIR/index.json"
WALL_CACHE="$HOME/.cache/current-wallpaper"
PICKER_QML="$OMARCHY_DIR/wallpaper-picker/shell.qml"
ROFI_RASI="$HOME/.config/rofi/omarchy-wallpaper.rasi"
ICON_THEME_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/icon-theme"
ICON_VARIANT_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/icon-variant"
get_active_icon_theme() {
  local raw=""
  [ -f "$ICON_THEME_FILE" ] && raw="$(tr -d '[:space:]' < "$ICON_THEME_FILE" || true)"
  [ -z "$raw" ] && [ -f "$ICON_VARIANT_FILE" ] && raw="$(tr -d '[:space:]' < "$ICON_VARIANT_FILE" || true)"
  case "$raw" in
    dark|Maxy-Mono-Dark) printf 'Maxy-Mono-Dark\n' ;;
    blue|Maxy-Mono-Blue|"") printf 'Maxy-Mono-Blue\n' ;;
    *) printf '%s\n' "$raw" ;;
  esac
}
ensure_env() {
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    local ws
    for ws in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
      [[ "${ws##*/}" =~ ^wayland-[0-9]+$ ]] && [ -S "$ws" ] && { export WAYLAND_DISPLAY="${ws##*/}"; break; }
    done
  fi
  [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus" || true
}
inplace_write() { local dest="$1" dir tmp
  dir="$(dirname "$dest")"; mkdir -p "$dir"; tmp="$(mktemp "$dir/.wp.XXXXXX")"
  cat > "$tmp"; [ -L "$dest" ] && rm -f "$dest"
  if [ -f "$dest" ]; then cat "$tmp" > "$dest"; rm -f "$tmp"; else chmod 0644 "$tmp"; mv -f "$tmp" "$dest"; fi; }
list_wallpapers() { local dirs=() d
  for d in "$HOME/Pictures/Wallpapers" "$HOME/Pictures/wallpaper"; do [ -d "$d" ] && dirs+=("$d"); done
  [ "${#dirs[@]}" -gt 0 ] || return 0
  find -L "${dirs[@]}" -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print0 2>/dev/null | xargs -0 -r realpath | awk '!seen[$0]++' | sort -u; }
get_current() { local p=""
  [ -f "$WALL_CACHE" ] && p="$(head -n 1 "$WALL_CACHE" || true)"
  [ -z "$p" ] && [ -L "$CUR_DIR/wallpaper" ] && [ -e "$CUR_DIR/wallpaper" ] && p="$(realpath "$CUR_DIR/wallpaper" 2>/dev/null || true)"
  if [ -n "$p" ] && [ -f "$p" ]; then realpath "$p"; return 0; fi
  ensure_env
  if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v awww >/dev/null 2>&1; then
    p="$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n 1 || true)"
    [ -n "$p" ] && [ -f "$p" ] && { realpath "$p"; return 0; }; fi
  list_wallpapers | head -n 1; }
build_thumbs() { mkdir -p "$THUMB_DIR"
  local mbin="" c cur imgs=() img pids=() hashes=() sig h th
  if command -v magick >/dev/null 2>&1; then mbin="magick"
  else for c in /nix/store/*imagemagick*/bin/magick; do [ -x "$c" ] && { mbin="$c"; break; }; done; fi
  cur="$(get_current || true)"
  while IFS= read -r img; do [ -n "$img" ] && imgs+=("$img"); done < <(list_wallpapers)
  for img in "${imgs[@]}"; do
    sig="$(stat -c '%Y:%s' "$img" 2>/dev/null || echo 0:0)"
    h="$(printf '%s|%s' "$img" "$sig" | sha1sum | awk '{print $1}')"
    hashes+=("$h"); th="$THUMB_DIR/$h.jpg"
    if [ ! -s "$th" ] && [ -n "$mbin" ]; then
      (
        if "$mbin" "$img"[0] -auto-orient -thumbnail 480x270^ -gravity center -extent 480x270 -strip -quality 88 "$th.tmp.$$" 2>/dev/null; then
          mv -f "$th.tmp.$$" "$th"
        else
          rm -f "$th.tmp.$$"; fi
      ) &
      pids+=("$!")
      if [ "${#pids[@]}" -ge 6 ]; then wait "${pids[0]}" || true; pids=("${pids[@]:1}"); fi
    fi; done
  local pid; for pid in "${pids[@]}"; do wait "$pid" || true; done
  local tmp; tmp="$(mktemp "$THUMB_DIR/.idx.XXXXXX")"
  local i; for i in "${!imgs[@]}"; do
    th="$THUMB_DIR/${hashes[$i]}.jpg"; [ -s "$th" ] || th="${imgs[$i]}"
    jq -cn --arg path "${imgs[$i]}" --arg thumb "$th" '{path:$path,thumb:$thumb}' >> "$tmp"; done
  jq -s --arg cw "$cur" '{current_wallpaper:$cw,items:.}' "$tmp" | inplace_write "$THUMB_INDEX"
  rm -f "$tmp"; }
apply_backend() { local img="$1" tr="${2:-fade}" dur="${3:-0.4}" bin="" dbin="" n=0
  ensure_env
  if command -v swww >/dev/null 2>&1; then bin="swww"; dbin="swww-daemon"; elif command -v awww >/dev/null 2>&1; then bin="awww"; dbin="awww-daemon"; fi
  if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && [ -n "$bin" ]; then
    if ! "$bin" query >/dev/null 2>&1 && command -v "$dbin" >/dev/null 2>&1; then
      nohup "$dbin" >/dev/null 2>&1 &
      while [ "$n" -lt 20 ]; do "$bin" query >/dev/null 2>&1 && break; sleep 0.1; n=$((n + 1)); done; fi
    [ "$tr" = "none" ] && dur="0"
    "$bin" img "$img" --resize crop --transition-type "$tr" --transition-fps 60 --transition-duration "$dur" >/dev/null 2>&1 || true
  elif [ -n "${DISPLAY:-}" ] && command -v feh >/dev/null 2>&1; then
    feh --bg-fill "$img" >/dev/null 2>&1 || true; fi; }
cmd_set() { local notify=1 run_mat=1 force_mat=0 tr="fade" target=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -q|--quiet|--no-notify) notify=0 ;; --no-remember) ;; --no-matugen) run_mat=0 ;; --force-matugen) force_mat=1 ;;
      -t|--transition) shift; tr="${1:-fade}" ;; *) target="$1" ;;
    esac; shift; done
  if [ ! -f "$target" ] && [ -f "$HOME/Pictures/wallpaper/$target" ]; then
    target="$HOME/Pictures/wallpaper/$target"
  elif [ ! -f "$target" ] && [ -f "$HOME/Pictures/Wallpapers/$target" ]; then
    target="$HOME/Pictures/Wallpapers/$target"
  fi
  [ -f "$target" ] || { echo "omarchy-wallpaper: not found: $target" >&2; exit 1; }
  local res; res="$(realpath "$target")"
  mkdir -p "$CUR_DIR" "$HOME/.cache"
  ln -sfn "$res" "$CUR_DIR/wallpaper"
  printf '%s\n' "$res" | inplace_write "$CUR_DIR/wallpaper.path"
  printf '%s\n' "$res" | inplace_write "$WALL_CACHE"
  apply_backend "$res" "$tr" "0.4"
  [ -f "$THUMB_INDEX" ] && jq --arg cw "$res" '.current_wallpaper = $cw' "$THUMB_INDEX" | inplace_write "$THUMB_INDEX"
  if [ "$force_mat" -eq 1 ]; then omarchy-theme matugen --no-notify "$res" >/dev/null 2>&1 || true
  elif [ "$run_mat" -eq 1 ]; then omarchy-theme matugen --auto --no-notify "$res" >/dev/null 2>&1 || true; fi
  if [ "$notify" -eq 1 ] && command -v notify-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    notify-send -u low -t 2000 -a "Maxy Wallpaper" -i "$res" -h string:x-dunst-stack-tag:omarchy-wallpaper "  Maxy Wallpaper" "$(basename "$res")" >/dev/null 2>&1 || true; fi
  printf '%s\n' "$res"; }
cmd_cycle() { local mode="$1" walls=() w cur idx=-1 i next_idx=0
  while IFS= read -r w; do walls+=("$w"); done < <(list_wallpapers)
  [ "${#walls[@]}" -gt 0 ] || exit 1
  cur="$(get_current || true)"
  for i in "${!walls[@]}"; do [ "${walls[$i]}" = "$cur" ] && { idx="$i"; break; }; done
  case "$mode" in
    next) next_idx=$(( (idx + 1) % ${#walls[@]} )) ;;
    prev) [ "$idx" -le 0 ] && next_idx=$(( ${#walls[@]} - 1 )) || next_idx=$(( idx - 1 )) ;;
    random) next_idx=$(( RANDOM % ${#walls[@]} )); [ "${#walls[@]}" -gt 1 ] && [ "$next_idx" -eq "$idx" ] && next_idx=$(( (next_idx + 1) % ${#walls[@]} )) ;;
  esac
  cmd_set --transition fade "${walls[$next_idx]}"; }
cmd_menu() { local backend="auto" fg=0 itheme
  while [ $# -gt 0 ]; do
    case "$1" in --rofi) backend="rofi" ;; --qml|--quickshell) backend="qml" ;; --island) backend="island" ;; --foreground) fg=1 ;; esac; shift; done
  ensure_env
  if [[ "$backend" == @(auto|island) ]] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && command -v quickshell-bar >/dev/null 2>&1; then
    exec quickshell-bar compact walls
  fi
  if [ "$backend" != "rofi" ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && command -v quickshell >/dev/null 2>&1 && [ -f "$PICKER_QML" ]; then
    local qpat='^(/[^ ]*/)?\.?quickshell(-wrapped)? .*omarchy/wallpaper-picker/shell\.qml'
    if pgrep -u "$(id -u)" -f "$qpat" >/dev/null 2>&1; then pkill -u "$(id -u)" -f "$qpat" >/dev/null 2>&1 || true; exit 0; fi
    build_thumbs
    [ "$fg" -eq 1 ] && exec quickshell -n -p "$PICKER_QML"
    nohup quickshell -n -p "$PICKER_QML" >/dev/null 2>&1 & exit 0; fi
  if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true; exit 0; fi
  build_thumbs
  itheme="$(get_active_icon_theme)"
  local cur paths=() thumbs=() sel=0 idx=0 i p th chosen=""
  cur="$(jq -r '.current_wallpaper // empty' "$THUMB_INDEX")"
  while IFS=$'\t' read -r p th; do
    [ -n "$p" ] || continue; paths+=("$p"); thumbs+=("$th"); [ "$p" = "$cur" ] && sel="$idx"
    idx=$((idx + 1))
  done < <(jq -r '.items[] | [.path, .thumb] | @tsv' "$THUMB_INDEX")
  local args=(-dmenu -no-custom -show-icons -icon-theme "$itheme" -format "i" -selected-row "$sel")
  [ -f "$ROFI_RASI" ] && args+=(-theme "$ROFI_RASI")
  chosen="$(
    for i in "${!paths[@]}"; do
      printf '%s\0icon\x1f%s\n' "$i" "${thumbs[$i]}"
    done | rofi "${args[@]}"
  )" || exit 0
  [[ "$chosen" =~ ^[0-9]+$ ]] && [ "$chosen" -lt "${#paths[@]}" ] && cmd_set --force-matugen --no-notify "${paths[$chosen]}"
}
case "${1:-}" in
  menu)           shift; cmd_menu "$@" ;; set)            shift; cmd_set "$@" ;;
  apply-selected) shift; cmd_set --force-matugen --no-notify "$@" ;; next|prev|random) cmd_cycle "$1" ;;
  restore)
    t="$(get_current || true)"; [ -n "$t" ] && [ -f "$t" ] || exit 0
    ra=(--no-notify --transition fade); [ -f "$CUR_DIR/name" ] && [ "$(tr -d '[:space:]' < "$CUR_DIR/name")" != "matugen" ] && ra+=(--no-matugen)
    cmd_set "${ra[@]}" "$t" ;; sync-theme)     get_current || true ;; sync-catalog)   build_thumbs ;;
  list)           if [ "${2:-}" = "--json" ]; then build_thumbs; cat "$THUMB_INDEX"; else list_wallpapers; fi ;;
  current)        get_current ;;
  *) echo "Usage: omarchy-wallpaper {menu|set|apply-selected|next|prev|random|restore|sync-catalog|list|current}" >&2; exit 1 ;;
esac
