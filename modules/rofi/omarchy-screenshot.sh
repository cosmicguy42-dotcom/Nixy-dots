export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-screenshot — Smart / Region / Window / Fullscreen Wayland Screenshot
# Supports click-to-snap window or drag region over hyprpicker freeze, satty,
# wl-copy, and NixOS notification.
# ==============================================================================

DIR="${OMARCHY_SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
mkdir -p "$DIR"
FILE="$DIR/Screenshot-$(date +'%Y-%m-%d_%H-%M-%S').png"

FREEZE_PID=""
cleanup() {
  if [ -n "$FREEZE_PID" ]; then
    kill "$FREEZE_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

start_freeze() {
  if command -v hyprpicker >/dev/null 2>&1; then
    hyprpicker -r -z >/dev/null 2>&1 &
    FREEZE_PID="$!"
    sleep 0.12
  fi
}

stop_freeze() {
  if [ -n "$FREEZE_PID" ]; then
    kill "$FREEZE_PID" 2>/dev/null || true
    wait "$FREEZE_PID" 2>/dev/null || true
    FREEZE_PID=""
  fi
}

get_window_rects() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    local ws_id
    ws_id="$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id // empty' || true)"
    if [ -n "$ws_id" ]; then
      hyprctl clients -j 2>/dev/null | jq -r --argjson ws "$ws_id" '
        .[] | select(.mapped == true and .hidden == false and .workspace.id == $ws) |
        "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"
      ' || true
    fi
  fi
}

MODE="${1:-smart}"
USE_SATTY=1
if [ "${2:-}" = "--raw" ]; then
  USE_SATTY=0
fi

case "$MODE" in
  smart)
    start_freeze
    RECTS="$(get_window_rects || true)"
    GEOM=""
    if [ -n "$RECTS" ]; then
      GEOM="$(printf '%s\n' "$RECTS" | slurp 2>/dev/null)" || exit 0
    else
      GEOM="$(slurp 2>/dev/null)" || exit 0
    fi
    [ -n "$GEOM" ] || exit 0
    if [ "$USE_SATTY" -eq 1 ] && command -v satty >/dev/null 2>&1; then
      grim -g "$GEOM" - | satty --filename - --output-filename "$FILE" --copy-command wl-copy
      stop_freeze
      exit 0
    fi
    grim -g "$GEOM" "$FILE"
    stop_freeze
    ;;
  region)
    start_freeze
    GEOM="$(slurp 2>/dev/null)" || exit 0
    [ -n "$GEOM" ] || exit 0
    if [ "$USE_SATTY" -eq 1 ] && command -v satty >/dev/null 2>&1; then
      grim -g "$GEOM" - | satty --filename - --output-filename "$FILE" --copy-command wl-copy
      stop_freeze
      exit 0
    fi
    grim -g "$GEOM" "$FILE"
    stop_freeze
    ;;
  window)
    GEOM=""
    if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
      GEOM="$(mmsg get focusing-client 2>/dev/null | jq -r 'if .x != null then "\(.x),\(.y) \(.width)x\(.height)" else empty end' || true)"
    elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
      GEOM="$(hyprctl activewindow -j 2>/dev/null | jq -r 'if .at and .size then "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])" else empty end' || true)"
    fi
    if [ -n "$GEOM" ]; then
      grim -g "$GEOM" "$FILE"
    else
      grim "$FILE"
    fi
    ;;
  full|fullscreen|*)
    grim "$FILE"
    ;;
esac

if [ -f "$FILE" ]; then
  if command -v wl-copy >/dev/null 2>&1; then
    wl-copy < "$FILE" || true
  fi
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 3000 -a "NixOS Capture" -i "$FILE" \
      -h string:x-dunst-stack-tag:omarchy-screenshot \
      "  Screenshot Saved" "$(basename "$FILE") (copied to clipboard)" >/dev/null 2>&1 || true
  fi
  printf '%s\n' "$FILE"
fi
