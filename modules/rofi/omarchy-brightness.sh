export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-brightness — Display & Keyboard Backlight Controller with OSD
# Fine 1% stepping below 5% on display backlight; supports --kbd up|down|cycle
# ==============================================================================

get_display_pct() {
  local raw
  raw="$(brightnessctl --class=backlight -m 2>/dev/null | head -n 1 || true)"
  [ -n "$raw" ] || { echo 0; return 0; }
  awk -F',' '{gsub(/%/, "", $4); print ($4 != "" ? $4 : 0)}' <<<"$raw"
}

find_kbd_device() {
  brightnessctl --list -m 2>/dev/null | awk -F',' '$2 == "leds" && $1 ~ /(kbd|keyboard).*backlight/ {print $1; exit}'
}

handle_kbd() {
  local mode="${1:-cycle}"
  local dev
  dev="$(find_kbd_device || true)"
  if [ -z "$dev" ]; then
    omarchy-osd -i "keyboard" -m "No keyboard backlight"
    exit 0
  fi

  local cur max next
  read -r cur max < <(brightnessctl -d "$dev" -m 2>/dev/null | awk -F',' '{print $3, $5}')
  cur="${cur:-0}"
  max="${max:-1}"
  [ "$max" -gt 0 ] || max=1

  case "$mode" in
    up)
      next=$(( cur + 1 ))
      [ "$next" -gt "$max" ] && next="$max"
      ;;
    down)
      next=$(( cur - 1 ))
      [ "$next" -lt 0 ] && next=0
      ;;
    cycle|*)
      next=$(( (cur + 1) % (max + 1) ))
      ;;
  esac

  brightnessctl -d "$dev" set "$next" >/dev/null 2>&1 || true
  local pct=$(( (next * 100) / max ))
  omarchy-osd -i "keyboard" -p "$pct" -m "Keyboard: ${pct}%"
}

if [ "${1:-}" = "--kbd" ]; then
  shift
  handle_kbd "${1:-cycle}"
  exit 0
fi

if ! command -v brightnessctl >/dev/null 2>&1; then
  exit 1
fi

cur="$(get_display_pct)"
cmd="${1:-status}"

case "$cmd" in
  up|raise|+5%)
    if [ "$cur" -lt 5 ]; then
      brightnessctl --class=backlight set +1% >/dev/null 2>&1 || true
    else
      brightnessctl --class=backlight set +5% >/dev/null 2>&1 || true
    fi
    ;;
  down|lower|5%-)
    if [ "$cur" -le 1 ]; then
      brightnessctl --class=backlight set 1% >/dev/null 2>&1 || true
    elif [ "$cur" -le 5 ]; then
      brightnessctl --class=backlight set 1%- >/dev/null 2>&1 || true
    else
      brightnessctl --class=backlight set 5%- >/dev/null 2>&1 || true
    fi
    ;;
  max|100%)
    brightnessctl --class=backlight set 100% >/dev/null 2>&1 || true
    ;;
  min|1%)
    brightnessctl --class=backlight set 1% >/dev/null 2>&1 || true
    ;;
  +[0-9]*%|[0-9]*%-|[0-9]*%)
    brightnessctl --class=backlight set "$cmd" >/dev/null 2>&1 || true
    ;;
  status|--status)
    printf '%s%%\n' "$cur"
    exit 0
    ;;
  *)
    echo "Usage: omarchy-brightness {up|down|max|min|+N%|N%-|--kbd [up|down|cycle]|status}" >&2
    exit 1
    ;;
esac

new_pct="$(get_display_pct)"
omarchy-osd -i "brightness" -p "$new_pct" -m "${new_pct}%"
