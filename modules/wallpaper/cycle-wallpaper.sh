# ==============================================================================
# cycle-wallpaper — Fast Wallpaper Cycler
# Scans ~/.config/themes/<theme>/backgrounds/, ~/Pictures/Wallpapers/, and
# ~/Pictures/wallpaper/ (.png, .jpg, .jpeg, .webp), updates ~/.cache/current-wallpaper,
# applies via `swww img <path> --transition-type fade --transition-duration 0.4`,
# and triggers dynamic matugen sync when enabled.
# ==============================================================================
export PATH="$HOME/.local/bin:$PATH"

CACHE_FILE="$HOME/.cache/current-wallpaper"
OMARCHY_DIR="${OMARCHY_CONFIG_DIR:-$HOME/.config/omarchy}"
OMARCHY_CURRENT_DIR="$OMARCHY_DIR/current"
THUMB_INDEX="$HOME/.cache/wallpaper-thumbs/index.json"

ensure_session_env() {
  local uid
  uid="$(id -u)"
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$uid}"
  if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
  fi
  if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/wayland-0" ]; then
    export WAYLAND_DISPLAY="wayland-0"
  fi
}

cur_theme="tokyo-night"
[ -f "$OMARCHY_CURRENT_DIR/theme.name" ] && cur_theme="$(tr -d '[:space:]' < "$OMARCHY_CURRENT_DIR/theme.name")"

search_dirs=()
for d in \
  "$HOME/.config/themes/$cur_theme/backgrounds" \
  "$OMARCHY_DIR/themes/$cur_theme/backgrounds" \
  "$HOME/Pictures/Wallpapers" \
  "$HOME/Pictures/wallpaper"; do
  [ -d "$d" ] && search_dirs+=("$d")
done

if [ "${#search_dirs[@]}" -eq 0 ]; then
  echo "cycle-wallpaper: no wallpaper directories found" >&2
  exit 1
fi

mapfile -t WALLS < <(
  find -L "${search_dirs[@]}" -maxdepth 2 -type f \( \
    -iname '*.png' -o \
    -iname '*.jpg' -o \
    -iname '*.jpeg' -o \
    -iname '*.webp' \
  \) -print0 2>/dev/null | xargs -0 -r realpath | awk '!seen[$0]++' | sort -u
)

COUNT="${#WALLS[@]}"
if [ "$COUNT" -eq 0 ]; then
  echo "cycle-wallpaper: no images found" >&2
  exit 1
fi

CUR=""
if [ -f "$CACHE_FILE" ]; then
  CUR="$(head -n 1 "$CACHE_FILE" || true)"
elif [ -L "$OMARCHY_CURRENT_DIR/wallpaper" ] && [ -e "$OMARCHY_CURRENT_DIR/wallpaper" ]; then
  CUR="$(realpath "$OMARCHY_CURRENT_DIR/wallpaper" 2>/dev/null || true)"
fi

IDX=-1
for i in "${!WALLS[@]}"; do
  if [ "${WALLS[$i]}" = "$CUR" ]; then
    IDX="$i"
    break
  fi
done

DIR_STEP=1
case "${1:-next}" in
  prev|--prev|-p) DIR_STEP=-1 ;;
  random|--random|-r)
    if [ "$COUNT" -gt 1 ]; then
      NEXT_IDX=$(( RANDOM % COUNT ))
      [ "$NEXT_IDX" -eq "$IDX" ] && NEXT_IDX=$(( (NEXT_IDX + 1) % COUNT ))
    else
      NEXT_IDX=0
    fi
    ;;
  next|--next|"") DIR_STEP=1 ;;
  *)
    echo "Usage: cycle-wallpaper [next|prev|random]" >&2
    exit 1
    ;;
esac

if [ "${1:-next}" != "random" ] && [ "${1:-next}" != "--random" ] && [ "${1:-next}" != "-r" ]; then
  if [ "$DIR_STEP" -lt 0 ] && [ "$IDX" -le 0 ]; then
    NEXT_IDX=$(( COUNT - 1 ))
  else
    NEXT_IDX=$(( (IDX + DIR_STEP + COUNT) % COUNT ))
  fi
fi

CHOSEN="${WALLS[$NEXT_IDX]}"

mkdir -p "$(dirname "$CACHE_FILE")" "$OMARCHY_CURRENT_DIR"
printf '%s\n' "$CHOSEN" > "$CACHE_FILE.tmp.$$" && cat "$CACHE_FILE.tmp.$$" > "$CACHE_FILE" && rm -f "$CACHE_FILE.tmp.$$"
ln -sfn "$CHOSEN" "$OMARCHY_CURRENT_DIR/wallpaper"
printf '%s\n' "$CHOSEN" > "$OMARCHY_CURRENT_DIR/wallpaper.path"

ensure_session_env

swww_cmd="awww"
daemon_cmd="awww-daemon"
if command -v swww >/dev/null 2>&1; then
  swww_cmd="swww"
  daemon_cmd="swww-daemon"
fi

if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && command -v "$swww_cmd" >/dev/null 2>&1; then
  if ! "$swww_cmd" query >/dev/null 2>&1 && command -v "$daemon_cmd" >/dev/null 2>&1; then
    nohup "$daemon_cmd" >/dev/null 2>&1 &
    attempt=0
    while [ "$attempt" -lt 20 ]; do
      "$swww_cmd" query >/dev/null 2>&1 && break
      sleep 0.1
      attempt=$((attempt + 1))
    done
  fi
  "$swww_cmd" img "$CHOSEN" \
    --resize crop \
    --transition-type fade \
    --transition-duration 0.4 \
    --transition-fps 60 >/dev/null 2>&1 || true
elif [ -n "${DISPLAY:-}" ] && command -v feh >/dev/null 2>&1; then
  feh --bg-fill "$CHOSEN" >/dev/null 2>&1 || true
fi

if [ -f "$THUMB_INDEX" ] && command -v jq >/dev/null 2>&1; then
  tmp_idx="$(mktemp "$HOME/.cache/wallpaper-thumbs/.idx.tmp.XXXXXX")"
  jq --arg cw "$CHOSEN" '.current_wallpaper = $cw' "$THUMB_INDEX" > "$tmp_idx" && cat "$tmp_idx" > "$THUMB_INDEX" && rm -f "$tmp_idx"
fi

if [ -f "$HOME/.config/waypaper/config.ini" ]; then
  wp_tmp="$(mktemp "$HOME/.config/waypaper/.wp.tmp.XXXXXX")"
  sed "s|^wallpaper = .*|wallpaper = $CHOSEN|" "$HOME/.config/waypaper/config.ini" > "$wp_tmp" && cat "$wp_tmp" > "$HOME/.config/waypaper/config.ini" && rm -f "$wp_tmp"
fi

if command -v omarchy-matugen >/dev/null 2>&1; then
  omarchy-matugen --auto --no-notify "$CHOSEN" >/dev/null 2>&1 || true
fi

printf '%s\n' "$CHOSEN"
