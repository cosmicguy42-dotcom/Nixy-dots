export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-toggle-dnd — Toggle Dunst Do Not Disturb + Bar Indicator + OSD
# State: $HOME/.local/state/omarchy/indicators/dnd
# ==============================================================================

IND_DIR="$HOME/.local/state/omarchy/indicators"
STATE_FILE="$IND_DIR/dnd"
mkdir -p "$IND_DIR"

refresh_indicators() {
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true
  fi
}

is_paused() {
  if command -v dunstctl >/dev/null 2>&1 && pgrep -u "$(id -u)" -x '\.?dunst(-wrapped)?' >/dev/null 2>&1; then
    [ "$(dunstctl is-paused 2>/dev/null || echo false)" = "true" ]
    return $?
  fi
  [ -f "$STATE_FILE" ]
}

set_dnd() {
  local target="$1"
  if [ "$target" = "on" ]; then
    touch "$STATE_FILE"
    if command -v dunstctl >/dev/null 2>&1; then
      dunstctl set-paused true >/dev/null 2>&1 || true
    fi
    refresh_indicators
    omarchy-osd -i "dnd" -m "Do Not Disturb: On"
  else
    rm -f "$STATE_FILE"
    if command -v dunstctl >/dev/null 2>&1; then
      dunstctl set-paused false >/dev/null 2>&1 || true
    fi
    refresh_indicators
    omarchy-osd -i "dnd" -m "Do Not Disturb: Off"
  fi
}

case "${1:-toggle}" in
  --status|status)
    if is_paused; then
      touch "$STATE_FILE"
      jq -cn '{active: true, text: "󰂛", tooltip: "Do Not Disturb: On"}'
    else
      rm -f "$STATE_FILE"
      jq -cn '{active: false, text: "", tooltip: "Do Not Disturb: Off"}'
    fi
    ;;
  --on|on)
    set_dnd on
    ;;
  --off|off)
    set_dnd off
    ;;
  toggle|"")
    if is_paused; then
      set_dnd off
    else
      set_dnd on
    fi
    ;;
  *)
    echo "Usage: omarchy-toggle-dnd [toggle|--on|--off|--status]" >&2
    exit 1
    ;;
esac
