export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-clipboard — Wayland Clipboard History Picker (cliphist + rofi)
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

if ! command -v cliphist >/dev/null 2>&1; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 2500 -a "NixOS Clipboard" -i nix-snowflake \
      "  Clipboard" "cliphist is not installed" >/dev/null 2>&1 || true
  fi
  exit 1
fi

if [ "${1:-}" = "--wipe" ] || [ "${1:-}" = "wipe" ]; then
  cliphist wipe
  omarchy-osd -i "info" -m "Clipboard History Cleared" 2>/dev/null || true
  exit 0
fi

if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
  exit 0
fi

ITEMS="$(cliphist list 2>/dev/null || true)"
if [ -z "$ITEMS" ]; then
  omarchy-osd -i "info" -m "Clipboard Empty" 2>/dev/null || true
  exit 0
fi

args=(-dmenu -i -no-custom -p "  Clipboard")
[ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI" -theme-str 'window { width: 420px; } listview { lines: 8; }')

CHOSEN="$(printf '%s\n' "$ITEMS" | rofi "${args[@]}")" || exit 0
if [ -n "$CHOSEN" ]; then
  printf '%s' "$CHOSEN" | cliphist decode | wl-copy
fi
