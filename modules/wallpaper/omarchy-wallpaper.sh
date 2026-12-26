export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-wallpaper — Horizontal Filmstrip Wallpaper Picker, Thumbnail Cacher & Engine
# Scans ~/.config/themes/<theme>/backgrounds/, ~/Pictures/Wallpapers/, and
# ~/Pictures/wallpaper/ for .png, .jpg, .jpeg, .webp (deduplicated by realpath),
# caches 480x270 thumbnails in ~/.cache/wallpaper-thumbs/, applies via swww,
# saves ~/.cache/current-wallpaper, and runs omarchy-matugen automatically.
# ==============================================================================

OMARCHY_DIR="${OMARCHY_CONFIG_DIR:-$HOME/.config/omarchy}"
THEMES_DIR="$OMARCHY_DIR/themes"
SHARED_THEMES_DIR="$HOME/.config/themes"
CURRENT_DIR="$OMARCHY_DIR/current"
STATE_DIR="$OMARCHY_DIR/state"
THEME_WALL_DIR="$STATE_DIR/wallpapers"
THUMB_DIR="$HOME/.cache/wallpaper-thumbs"
THUMB_INDEX="$THUMB_DIR/index.json"
CURRENT_WALL_CACHE="$HOME/.cache/current-wallpaper"
PICKER_QML="$OMARCHY_DIR/wallpaper-picker/shell.qml"
ROFI_WALL_RASI="$HOME/.config/rofi/omarchy-wallpaper.rasi"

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

inplace_write() {
  local dest="$1"
  local dir tmp
  dir="$(dirname "$dest")"
  mkdir -p "$dir"
  tmp="$(mktemp "$dir/.wall.tmp.XXXXXX")"
  cat > "$tmp"
  if [ -L "$dest" ]; then
    rm -f "$dest"
  fi
  if [ -f "$dest" ]; then
    chmod 0644 "$dest" 2>/dev/null || true
    cat "$tmp" > "$dest"
    rm -f "$tmp"
  else
    chmod 0644 "$tmp"
    mv -f "$tmp" "$dest"
  fi
}

get_current_theme() {
  local cur=""
  if [ -f "$CURRENT_DIR/theme.name" ]; then
    cur="$(tr -d '[:space:]' < "$CURRENT_DIR/theme.name")"
  elif [ -f "$HOME/.config/current-theme/name" ]; then
    cur="$(tr -d '[:space:]' < "$HOME/.config/current-theme/name")"
  fi
  printf '%s\n' "${cur:-tokyo-night}"
}

find_magick_bin() {
  if command -v magick >/dev/null 2>&1; then
    command -v magick
    return 0
  fi
  local cand
  for cand in /nix/store/*imagemagick*/bin/magick; do
    if [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

# Scan ~/.config/themes/<theme>/backgrounds/, ~/Pictures/Wallpapers/, and ~/Pictures/wallpaper/
list_wallpapers() {
  local cur_theme
  cur_theme="$(get_current_theme)"
  local search_dirs=()
  local d
  for d in \
    "$SHARED_THEMES_DIR/$cur_theme/backgrounds" \
    "$THEMES_DIR/$cur_theme/backgrounds" \
    "$HOME/Pictures/Wallpapers" \
    "$HOME/Pictures/wallpaper"; do
    [ -d "$d" ] && search_dirs+=("$d")
  done
  [ "${#search_dirs[@]}" -gt 0 ] || return 0

  find -L "${search_dirs[@]}" -maxdepth 2 -type f \( \
    -iname '*.png' -o \
    -iname '*.jpg' -o \
    -iname '*.jpeg' -o \
    -iname '*.webp' \
  \) -print0 2>/dev/null | xargs -0 -r realpath | awk '!seen[$0]++' | sort -u
}

get_current_wallpaper() {
  local p=""
  if [ -f "$CURRENT_WALL_CACHE" ]; then
    p="$(head -n 1 "$CURRENT_WALL_CACHE" || true)"
  elif [ -L "$CURRENT_DIR/wallpaper" ] && [ -e "$CURRENT_DIR/wallpaper" ]; then
    p="$(realpath "$CURRENT_DIR/wallpaper" 2>/dev/null || true)"
  elif [ -f "$CURRENT_DIR/wallpaper.path" ]; then
    p="$(head -n 1 "$CURRENT_DIR/wallpaper.path" || true)"
  fi
  if [ -n "$p" ] && [ -f "$p" ]; then
    realpath "$p"
    return 0
  fi

  ensure_session_env
  if [ -n "${WAYLAND_DISPLAY:-}" ] && command -v awww >/dev/null 2>&1; then
    p="$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n 1 || true)"
    if [ -n "$p" ] && [ -f "$p" ]; then
      realpath "$p"
      return 0
    fi
  fi

  list_wallpapers | head -n 1
}

# Pre-generate/cache 480x270 16:9 center-cropped .jpg thumbnails in ~/.cache/wallpaper-thumbs/
build_thumb_cache() {
  mkdir -p "$THUMB_DIR" "$STATE_DIR"
  local magick_bin=""
  magick_bin="$(find_magick_bin || true)"

  local cur_wall
  cur_wall="$(get_current_wallpaper || true)"

  local imgs=()
  local img
  while IFS= read -r img; do
    [ -n "$img" ] && imgs+=("$img")
  done < <(list_wallpapers)

  local pids=()
  local hashes=()
  local sig hash thumb

  for img in "${imgs[@]}"; do
    sig="$(stat -c '%Y:%s' "$img" 2>/dev/null || echo '0:0')"
    hash="$(printf '%s|%s' "$img" "$sig" | sha1sum | awk '{print $1}')"
    hashes+=("$hash")
    thumb="$THUMB_DIR/$hash.jpg"
    if [ ! -s "$thumb" ] && [ -n "$magick_bin" ]; then
      (
        if "$magick_bin" "$img"[0] -auto-orient -thumbnail 480x270^ -gravity center -extent 480x270 -strip -quality 88 "$thumb.tmp.$$" 2>/dev/null; then
          mv -f "$thumb.tmp.$$" "$thumb"
        else
          rm -f "$thumb.tmp.$$"
        fi
      ) &
      pids+=("$!")
      if [ "${#pids[@]}" -ge 6 ]; then
        wait "${pids[0]}" || true
        pids=("${pids[@]:1}")
      fi
    fi
  done

  local pid
  for pid in "${pids[@]}"; do
    wait "$pid" || true
  done

  local jsonl_tmp
  jsonl_tmp="$(mktemp "$THUMB_DIR/.index-lines.XXXXXX")"
  local i
  for i in "${!imgs[@]}"; do
    img="${imgs[$i]}"
    thumb="$THUMB_DIR/${hashes[$i]}.jpg"
    [ -s "$thumb" ] || thumb="$img"
    jq -cn --arg path "$img" --arg thumb "$thumb" '{path: $path, thumb: $thumb}' >> "$jsonl_tmp"
  done

  jq -s --arg cw "$cur_wall" '{current_wallpaper: $cw, items: .}' "$jsonl_tmp" | inplace_write "$THUMB_INDEX"
  inplace_write "$STATE_DIR/wallpaper-catalog.json" < "$THUMB_INDEX"
  rm -f "$jsonl_tmp"
}

apply_wallpaper_backend() {
  local img="$1"
  local transition="${2:-fade}"
  local dur="${3:-0.4}"
  ensure_session_env

  local swww_cmd=""
  local daemon_cmd=""
  if command -v swww >/dev/null 2>&1; then
    swww_cmd="swww"
    daemon_cmd="swww-daemon"
  elif command -v awww >/dev/null 2>&1; then
    swww_cmd="awww"
    daemon_cmd="awww-daemon"
  fi

  if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && [ -n "$swww_cmd" ]; then
    if ! "$swww_cmd" query >/dev/null 2>&1; then
      if command -v "$daemon_cmd" >/dev/null 2>&1; then
        nohup "$daemon_cmd" >/dev/null 2>&1 &
        local attempt=0
        while [ "$attempt" -lt 20 ]; do
          "$swww_cmd" query >/dev/null 2>&1 && break
          sleep 0.1
          attempt=$((attempt + 1))
        done
      fi
    fi
    [ "$transition" = "none" ] && dur="0"
    "$swww_cmd" img "$img" \
      --resize crop \
      --transition-type "$transition" \
      --transition-fps 60 \
      --transition-duration "$dur" >/dev/null 2>&1 || true
  elif [ -n "${DISPLAY:-}" ] && command -v feh >/dev/null 2>&1; then
    feh --bg-fill "$img" >/dev/null 2>&1 || true
  fi

  local wp_conf="$HOME/.config/waypaper/config.ini"
  if [ -f "$wp_conf" ]; then
    sed "s|^wallpaper = .*|wallpaper = $img|" "$wp_conf" | inplace_write "$wp_conf"
  fi
}

cmd_set() {
  local notify=1
  local remember_theme=1
  local run_matugen=1
  local force_matugen=0
  local transition="fade"
  local dur="0.4"
  local target=""

  while [ $# -gt 0 ]; do
    case "$1" in
      -q|--quiet|--no-notify) notify=0 ;;
      --no-remember) remember_theme=0 ;;
      --no-matugen) run_matugen=0 ;;
      --force-matugen) force_matugen=1 ;;
      -t|--transition)
        shift
        transition="${1:-fade}"
        ;;
      -*)
        echo "Unknown option: $1" >&2
        exit 1
        ;;
      *)
        target="$1"
        ;;
    esac
    shift
  done

  if [ -z "$target" ]; then
    echo "Usage: omarchy-wallpaper set [--no-notify] [--transition <type>] <path>" >&2
    exit 1
  fi

  if [ ! -f "$target" ] && [ -f "$HOME/Pictures/wallpaper/$target" ]; then
    target="$HOME/Pictures/wallpaper/$target"
  elif [ ! -f "$target" ] && [ -f "$HOME/Pictures/Wallpapers/$target" ]; then
    target="$HOME/Pictures/Wallpapers/$target"
  fi

  if [ ! -f "$target" ]; then
    echo "omarchy-wallpaper: file not found: $target" >&2
    exit 1
  fi

  local resolved
  resolved="$(realpath "$target")"

  mkdir -p "$CURRENT_DIR" "$THEME_WALL_DIR" "$HOME/.cache"
  ln -sfn "$resolved" "$CURRENT_DIR/wallpaper"
  printf '%s\n' "$resolved" | inplace_write "$CURRENT_DIR/wallpaper.path"
  printf '%s\n' "$resolved" | inplace_write "$CURRENT_WALL_CACHE"

  local cur_theme
  cur_theme="$(get_current_theme)"
  if [ "$remember_theme" -eq 1 ]; then
    printf '%s\n' "$resolved" | inplace_write "$THEME_WALL_DIR/$cur_theme.path"
  fi

  apply_wallpaper_backend "$resolved" "$transition" "$dur"

  if [ -f "$THUMB_INDEX" ]; then
    jq --arg cw "$resolved" '.current_wallpaper = $cw' "$THUMB_INDEX" | inplace_write "$THUMB_INDEX"
  fi

  if [ "$force_matugen" -eq 1 ] && command -v omarchy-matugen >/dev/null 2>&1; then
    omarchy-matugen --no-notify "$resolved" >/dev/null 2>&1 || true
  elif [ "$run_matugen" -eq 1 ] && command -v omarchy-matugen >/dev/null 2>&1; then
    omarchy-matugen --auto --no-notify "$resolved" >/dev/null 2>&1 || true
  fi

  if [ "$notify" -eq 1 ] && command -v notify-send >/dev/null 2>&1; then
    ensure_session_env
    if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
      notify-send -u low -t 2000 -a "NixOS Wallpaper" \
        -i "$resolved" \
        -h string:x-dunst-stack-tag:omarchy-wallpaper \
        "  NixOS Wallpaper" "$(basename "$resolved")" >/dev/null 2>&1 || true
    fi
  fi

  printf '%s\n' "$resolved"
}

cmd_sync_theme() {
  local notify=1
  local slug=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -q|--quiet|--no-notify) notify=0 ;;
      *) slug="$1" ;;
    esac
    shift
  done

  [ -n "$slug" ] || slug="$(get_current_theme)"
  local cur_wall=""
  cur_wall="$(get_current_wallpaper || true)"
  [ -n "$cur_wall" ] && [ -f "$cur_wall" ] || return 0

  if [ "$notify" -eq 0 ]; then
    printf '%s\n' "$cur_wall"
    return 0
  fi
  printf '%s\n' "$cur_wall"
}

cmd_restore() {
  local target=""
  if [ -f "$CURRENT_WALL_CACHE" ]; then
    target="$(head -n 1 "$CURRENT_WALL_CACHE" || true)"
  elif [ -L "$CURRENT_DIR/wallpaper" ] && [ -e "$CURRENT_DIR/wallpaper" ]; then
    target="$(realpath "$CURRENT_DIR/wallpaper" 2>/dev/null || true)"
  elif [ -f "$CURRENT_DIR/wallpaper.path" ]; then
    target="$(head -n 1 "$CURRENT_DIR/wallpaper.path" || true)"
  fi
  if [ -z "$target" ] || [ ! -f "$target" ]; then
    target="$(list_wallpapers | head -n 1 || true)"
  fi
  [ -n "$target" ] && [ -f "$target" ] || return 0
  local restore_args=(--no-notify --no-remember --transition fade)
  if [ -f "$CURRENT_DIR/theme.name" ] && [ "$(tr -d '[:space:]' < "$CURRENT_DIR/theme.name")" != "matugen" ]; then
    restore_args+=(--no-matugen)
  fi
  cmd_set "${restore_args[@]}" "$target"
}

cmd_cycle() {
  local mode="$1"
  local walls=()
  local w
  while IFS= read -r w; do
    walls+=("$w")
  done < <(list_wallpapers)

  local count="${#walls[@]}"
  if [ "$count" -eq 0 ]; then
    echo "omarchy-wallpaper: no wallpapers found" >&2
    exit 1
  fi

  local cur idx=-1 i
  cur="$(get_current_wallpaper || true)"
  for i in "${!walls[@]}"; do
    if [ "${walls[$i]}" = "$cur" ]; then
      idx="$i"
      break
    fi
  done

  local next_idx=0
  case "$mode" in
    next)
      next_idx=$(( (idx + 1) % count ))
      cmd_set --transition fade "${walls[$next_idx]}"
      ;;
    prev)
      if [ "$idx" -le 0 ]; then
        next_idx=$(( count - 1 ))
      else
        next_idx=$(( idx - 1 ))
      fi
      cmd_set --transition fade "${walls[$next_idx]}"
      ;;
    random)
      if [ "$count" -eq 1 ]; then
        next_idx=0
      else
        next_idx=$(( RANDOM % count ))
        [ "$next_idx" -eq "$idx" ] && next_idx=$(( (next_idx + 1) % count ))
      fi
      cmd_set --transition fade "${walls[$next_idx]}"
      ;;
  esac
}

cmd_list() {
  case "${1:-}" in
    --json)
      build_thumb_cache
      cat "$THUMB_INDEX"
      ;;
    ""|--all|-a|--pictures|-p)
      list_wallpapers
      ;;
    *)
      echo "Usage: omarchy-wallpaper list [--json]" >&2
      exit 1
      ;;
  esac
}

run_rofi_menu() {
  if ! command -v rofi >/dev/null 2>&1; then
    echo "omarchy-wallpaper: rofi is not installed" >&2
    exit 1
  fi

  if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
    exit 0
  fi

  build_thumb_cache
  local cur_wall
  cur_wall="$(jq -r '.current_wallpaper // empty' "$THUMB_INDEX")"

  local paths=()
  local rofi_input=""
  local sel_idx=0
  local idx=0
  local p thumb

  while IFS=$'\t' read -r p thumb; do
    [ -n "$p" ] || continue
    paths+=("$p")
    [ "$p" = "$cur_wall" ] && sel_idx="$idx"
    rofi_input+="${idx}"$'\0icon\x1f'"${thumb}"$'\n'
    idx=$((idx + 1))
  done < <(
    jq -r '.items[] | [.path, .thumb] | @tsv' "$THUMB_INDEX"
  )

  local args=(
    -dmenu
    -no-custom
    -show-icons
    -format "i"
    -selected-row "$sel_idx"
  )
  [ -f "$ROFI_WALL_RASI" ] && args+=(-theme "$ROFI_WALL_RASI")

  local chosen=""
  chosen="$(printf '%s' "$rofi_input" | rofi "${args[@]}")" || exit 0

  if [[ "$chosen" =~ ^[0-9]+$ ]] && [ "$chosen" -ge 0 ] && [ "$chosen" -lt "${#paths[@]}" ]; then
    cmd_set --force-matugen --no-notify "${paths[$chosen]}"
  fi
}

cmd_menu() {
  local backend="auto"
  local foreground_mode=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --rofi) backend="rofi" ;;
      --qml|--quickshell) backend="qml" ;;
      --foreground) foreground_mode=1 ;;
      *)
        echo "Usage: omarchy-wallpaper menu [--rofi|--qml]" >&2
        exit 1
        ;;
    esac
    shift
  done

  ensure_session_env

  if [ "$backend" != "rofi" ] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && command -v quickshell >/dev/null 2>&1 && [ -f "$PICKER_QML" ]; then
    local qs_pat='^(/[^ ]*/)?\.?quickshell(-wrapped)? .*omarchy/wallpaper-picker/shell\.qml'
    if pgrep -u "$(id -u)" -f "$qs_pat" >/dev/null 2>&1; then
      pkill -u "$(id -u)" -f "$qs_pat" >/dev/null 2>&1 || true
      exit 0
    fi
    build_thumb_cache
    if [ "$foreground_mode" -eq 1 ]; then
      exec quickshell -n -p "$PICKER_QML"
    else
      nohup quickshell -n -p "$PICKER_QML" >/dev/null 2>&1 &
      exit 0
    fi
  fi

  run_rofi_menu
}

usage() {
  cat <<'EOF'
Usage: omarchy-wallpaper <command> [options]

Commands:
  menu [--rofi|--qml]                      Open image-only horizontal filmstrip wallpaper picker
  set [--no-notify] [-t <type>] <path>     Apply wallpaper via swww & update ~/.cache/current-wallpaper
  apply-selected <path>                    Apply wallpaper + run matugen dynamic theme sync
  next                                     Cycle forward through wallpapers
  prev                                     Cycle backward through wallpapers
  random                                   Apply a random wallpaper
  restore                                  Restore saved wallpaper on session startup
  sync-theme [--no-notify] [<theme>]       Keep/sync wallpaper on theme change
  sync-catalog                             Build ~/.cache/wallpaper-thumbs/ cache & index
  list [--json]                            List discovered wallpapers
  current                                  Print active wallpaper path
  help                                     Show this help message
EOF
}

case "${1:-}" in
  menu)           shift; cmd_menu "$@" ;;
  set)            shift; cmd_set "$@" ;;
  apply-selected) shift; cmd_set --force-matugen --no-notify "$@" ;;
  next)           cmd_cycle next ;;
  prev)           cmd_cycle prev ;;
  random)         cmd_cycle random ;;
  restore)        cmd_restore ;;
  sync-theme)     shift; cmd_sync_theme "$@" ;;
  sync-catalog)   build_thumb_cache ;;
  list)           shift; cmd_list "$@" ;;
  current)        get_current_wallpaper ;;
  -h|--help|help|"") usage ;;
  *)
    echo "omarchy-wallpaper: unknown command '$1'" >&2
    usage >&2
    exit 1
    ;;
esac
