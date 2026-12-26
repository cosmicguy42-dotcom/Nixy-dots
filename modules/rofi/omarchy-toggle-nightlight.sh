export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-toggle-nightlight — Toggle 4000K Warm Screen Filter (hyprsunset/wlsunset)
# State: $HOME/.local/state/omarchy/indicators/nightlight
# ==============================================================================

UID_NUM="$(id -u)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/wayland-0" ]; then
  export WAYLAND_DISPLAY="wayland-0"
fi
IND_DIR="$HOME/.local/state/omarchy/indicators"
STATE_FILE="$IND_DIR/nightlight"
TEMP_K="${OMARCHY_NIGHTLIGHT_TEMP:-4000}"

mkdir -p "$IND_DIR"

refresh_indicators() {
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true
  fi
}

enable_nightlight() {
  local applied=0
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1 && command -v hyprsunset >/dev/null 2>&1; then
    if ! pgrep -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' >/dev/null 2>&1; then
      nohup hyprsunset -t "$TEMP_K" >/dev/null 2>&1 &
      sleep 0.2
    else
      hyprctl hyprsunset temperature "$TEMP_K" >/dev/null 2>&1 || true
    fi
    applied=1
  elif command -v wlsunset >/dev/null 2>&1; then
    pkill -u "$UID_NUM" -x '\.?wlsunset(-wrapped)?' 2>/dev/null || true
    nohup wlsunset -t "$TEMP_K" -T "$((TEMP_K + 1))" >/dev/null 2>&1 &
    applied=1
  elif command -v hyprsunset >/dev/null 2>&1; then
    pkill -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' 2>/dev/null || true
    nohup hyprsunset -t "$TEMP_K" >/dev/null 2>&1 &
    applied=1
  fi

  touch "$STATE_FILE"
  refresh_indicators
  if [ "$applied" -eq 1 ]; then
    omarchy-osd -i "nightlight" -m "Nightlight: ${TEMP_K}K"
  else
    omarchy-osd -i "nightlight" -m "Nightlight: On (install hyprsunset)"
  fi
}

disable_nightlight() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1 && pgrep -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' >/dev/null 2>&1; then
    hyprctl hyprsunset identity >/dev/null 2>&1 || pkill -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' 2>/dev/null || true
  else
    pkill -u "$UID_NUM" -x '\.?hyprsunset(-wrapped)?' 2>/dev/null || true
    pkill -u "$UID_NUM" -x '\.?wlsunset(-wrapped)?' 2>/dev/null || true
  fi
  rm -f "$STATE_FILE"
  refresh_indicators
  omarchy-osd -i "nightlight" -m "Nightlight: Off"
}

case "${1:-toggle}" in
  --status|status)
    if [ -f "$STATE_FILE" ]; then
      jq -cn --arg t "$TEMP_K" '{active: true, text: "󰔎", tooltip: ("Nightlight: " + $t + "K")}'
    else
      jq -cn '{active: false, text: "", tooltip: "Nightlight: Off"}'
    fi
    ;;
  --on|on)
    enable_nightlight
    ;;
  --off|off)
    disable_nightlight
    ;;
  toggle|"")
    if [ -f "$STATE_FILE" ]; then
      disable_nightlight
    else
      enable_nightlight
    fi
    ;;
  *)
    echo "Usage: omarchy-toggle-nightlight [toggle|--on|--off|--status]" >&2
    exit 1
    ;;
esac
