export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-ocr — Region Optical Character Recognition -> Clipboard (tesseract)
# ==============================================================================

FREEZE_PID=""
cleanup() {
  if [ -n "$FREEZE_PID" ]; then
    kill "$FREEZE_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if ! command -v tesseract >/dev/null 2>&1; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u normal -a "NixOS OCR" -i nix-snowflake \
      "  OCR Unavailable" "tesseract is not in PATH yet (run NixOS rebuild to install)." >/dev/null 2>&1 || true
  fi
  echo "omarchy-ocr: tesseract not found in PATH" >&2
  exit 1
fi

if command -v hyprpicker >/dev/null 2>&1; then
  hyprpicker -r -z >/dev/null 2>&1 &
  FREEZE_PID="$!"
  sleep 0.12
fi

GEOM="$(slurp 2>/dev/null)" || exit 0
[ -n "$GEOM" ] || exit 0

TEXT="$(grim -g "$GEOM" - | tesseract stdin stdout -l "${OMARCHY_OCR_LANGS:-eng}" --psm 6 2>/dev/null | sed 's/[[:space:]]*$//')"
if [ -n "$FREEZE_PID" ]; then
  kill "$FREEZE_PID" 2>/dev/null || true
  FREEZE_PID=""
fi

if [ -z "$TEXT" ]; then
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 2200 -a "NixOS OCR" -i nix-snowflake \
      -h string:x-dunst-stack-tag:omarchy-ocr \
      "  OCR" "No text detected in selected region" >/dev/null 2>&1 || true
  fi
  exit 0
fi

printf '%s' "$TEXT" | wl-copy
PREVIEW="$(tr '\n' ' ' <<<"$TEXT" | cut -c1-80)"
if command -v notify-send >/dev/null 2>&1; then
  notify-send -u low -t 2800 -a "NixOS OCR" -i nix-snowflake \
    -h string:x-dunst-stack-tag:omarchy-ocr \
    "  OCR Copied to Clipboard" "$PREVIEW" >/dev/null 2>&1 || true
fi
