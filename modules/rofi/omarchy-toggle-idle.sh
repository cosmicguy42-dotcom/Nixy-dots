export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-toggle-idle — Toggle Stay Awake (Idle & Sleep Inhibitor) + OSD
# State: $HOME/.local/state/omarchy/indicators/stay-awake
# ==============================================================================

UID_NUM="$(id -u)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
IND_DIR="$HOME/.local/state/omarchy/indicators"
STATE_FILE="$IND_DIR/stay-awake"
PID_FILE="$XDG_RUNTIME_DIR/omarchy-stay-awake.pid"

mkdir -p "$IND_DIR"

refresh_indicators() {
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true
  fi
}

is_active() {
  if [ -f "$PID_FILE" ]; then
    local pid
    pid="$(tr -d '[:space:]' < "$PID_FILE" 2>/dev/null || true)"
    if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
      touch "$STATE_FILE"
      return 0
    fi
    rm -f "$PID_FILE"
  fi
  [ -f "$STATE_FILE" ]
}

enable_stay_awake() {
  if [ -f "$PID_FILE" ]; then
    local old_pid
    old_pid="$(tr -d '[:space:]' < "$PID_FILE" 2>/dev/null || true)"
    [ -n "$old_pid" ] && kill "$old_pid" 2>/dev/null || true
    rm -f "$PID_FILE"
  fi
  if command -v systemd-inhibit >/dev/null 2>&1; then
    nohup systemd-inhibit \
      --what=idle:sleep \
      --who="omarchy-stay-awake" \
      --why="Stay Awake enabled via NixOS Control Menu" \
      --mode=block \
      sleep infinity >/dev/null 2>&1 &
    printf '%s\n' "$!" > "$PID_FILE"
  fi
  touch "$STATE_FILE"
  refresh_indicators
  omarchy-osd -i "stay-awake" -m "Stay Awake: On"
}

disable_stay_awake() {
  if [ -f "$PID_FILE" ]; then
    local pid
    pid="$(tr -d '[:space:]' < "$PID_FILE" 2>/dev/null || true)"
    if [ -n "$pid" ]; then
      pkill -P "$pid" 2>/dev/null || true
      kill "$pid" 2>/dev/null || true
    fi
    rm -f "$PID_FILE"
  fi
  pkill -u "$UID_NUM" -f 'systemd-inhibit.*omarchy-stay-awake' 2>/dev/null || true
  rm -f "$STATE_FILE"
  refresh_indicators
  omarchy-osd -i "stay-awake" -m "Stay Awake: Off"
}

case "${1:-toggle}" in
  --status|status)
    if is_active; then
      jq -cn '{active: true, text: "", tooltip: "Stay Awake: On"}'
    else
      jq -cn '{active: false, text: "", tooltip: "Stay Awake: Off"}'
    fi
    ;;
  --on|on)
    enable_stay_awake
    ;;
  --off|off)
    disable_stay_awake
    ;;
  toggle|"")
    if is_active; then
      disable_stay_awake
    else
      enable_stay_awake
    fi
    ;;
  *)
    echo "Usage: omarchy-toggle-idle [toggle|--on|--off|--status]" >&2
    exit 1
    ;;
esac
