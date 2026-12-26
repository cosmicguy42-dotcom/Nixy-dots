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

FROM_HUB=0
if [ "${1:-}" = "--from-hub" ]; then
  FROM_HUB=1
  shift
fi

if [ "${1:-}" = "--wipe" ] || [ "${1:-}" = "wipe" ]; then
  cliphist wipe
  omarchy-osd -i "info" -m "Clipboard History Cleared" 2>/dev/null || true
  exit 0
fi

if [ "$FROM_HUB" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
  exit 0
fi

ITEMS="$(cliphist list 2>/dev/null || true)"
if [ -z "$ITEMS" ]; then
  omarchy-osd -i "info" -m "Clipboard Empty" 2>/dev/null || true
  [ "$FROM_HUB" -eq 1 ] && exit 10
  exit 0
fi

args=(
  -dmenu -i -no-custom -p "  Clipboard"
  -kb-move-char-back "Control+b"
  -kb-move-char-forward "Control+f"
  -kb-accept-entry "Return,KP_Enter,Right"
  -kb-custom-1 "Left"
)
[ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI" -theme-str 'window { width: 420px; } listview { lines: 8; }')

rc=0
CHOSEN="$(printf '%s\n' "$ITEMS" | rofi "${args[@]}")" || rc=$?
if [ "$rc" -eq 10 ]; then
  [ "$FROM_HUB" -eq 1 ] && exit 10
  exit 0
elif [ "$rc" -ne 0 ]; then
  exit 0
fi
if [ -n "$CHOSEN" ]; then
  printf '%s' "$CHOSEN" | cliphist decode | wl-copy
fi
