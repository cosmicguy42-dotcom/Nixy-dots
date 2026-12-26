export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-qr — Region QR Code Scanner -> Clipboard (zbarimg)
# ==============================================================================

FREEZE_PID=""
cleanup() {
  if [ -n "$FREEZE_PID" ]; then
    kill "$FREEZE_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if ! command -v zbarimg >/dev/null 2>&1; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u normal -a "NixOS QR" -i nix-snowflake \
      "  QR Scanner Unavailable" "zbar (zbarimg) is not in PATH yet (run NixOS rebuild to install)." >/dev/null 2>&1 || true
  fi
  echo "omarchy-qr: zbarimg not found in PATH" >&2
  exit 1
fi

if command -v hyprpicker >/dev/null 2>&1; then
  hyprpicker -r -z >/dev/null 2>&1 &
  FREEZE_PID="$!"
  sleep 0.12
fi

GEOM="$(slurp 2>/dev/null)" || exit 0
[ -n "$GEOM" ] || exit 0

DECODED="$(grim -g "$GEOM" - | zbarimg -q --raw -Sdisable -Sqrcode.enable - 2>/dev/null || true)"
if [ -n "$FREEZE_PID" ]; then
  kill "$FREEZE_PID" 2>/dev/null || true
  FREEZE_PID=""
fi

if [ -z "$DECODED" ]; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 2200 -a "NixOS QR" -i nix-snowflake \
      -h string:x-dunst-stack-tag:omarchy-qr \
      "  QR Scanner" "No QR code detected in selected region" >/dev/null 2>&1 || true
  fi
  exit 0
fi

printf '%s' "$DECODED" | wl-copy
if command -v notify-send >/dev/null 2>&1; then
  notify-send -u low -t 2800 -a "NixOS QR" -i nix-snowflake \
    -h string:x-dunst-stack-tag:omarchy-qr \
    "  QR Copied to Clipboard" "$(tr '\n' ' ' <<<"$DECODED" | cut -c1-80)" >/dev/null 2>&1 || true
fi
