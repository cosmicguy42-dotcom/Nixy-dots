export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-bar-toggle — Quickshell Bar Visibility Controller (Waybar removed)
# Supports: visibility | hide | show | toggle | quickshell | status
# ==============================================================================

BAR_OFF_FILE="$HOME/.local/state/omarchy/toggles/bar-off"
mkdir -p "$(dirname "$BAR_OFF_FILE")"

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

current_status() {
  if [ -f "$BAR_OFF_FILE" ]; then
    echo "hidden"
  else
    echo "quickshell"
  fi
}

ensure_quickshell() {
  ensure_session_env
  rm -f "$BAR_OFF_FILE"
  pkill -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true
  if command -v quickshell-bar >/dev/null 2>&1; then
    quickshell-bar start >/dev/null 2>&1 || true
  fi
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call bar setVisible "true" >/dev/null 2>&1 || true
  fi
  echo "quickshell"
}

set_visibility() {
  local mode="$1"
  ensure_session_env
  pkill -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true

  if [ "$mode" = "toggle" ]; then
    if [ -f "$BAR_OFF_FILE" ]; then
      mode="show"
    else
      mode="hide"
    fi
  fi

  if [ "$mode" = "hide" ]; then
    touch "$BAR_OFF_FILE"
    if ! quickshell ipc -p "$HOME/.config/quickshell" call bar setVisible "false" >/dev/null 2>&1; then
      command -v quickshell-bar >/dev/null 2>&1 && quickshell-bar stop >/dev/null 2>&1 || true
    fi
    echo "hidden"
  else
    rm -f "$BAR_OFF_FILE"
    if ! quickshell ipc -p "$HOME/.config/quickshell" call bar setVisible "true" >/dev/null 2>&1; then
      command -v quickshell-bar >/dev/null 2>&1 && quickshell-bar start >/dev/null 2>&1 || true
    fi
    echo "visible"
  fi
}

case "${1:-toggle}" in
  quickshell)        ensure_quickshell ;;
  status)            current_status ;;
  visibility|toggle) set_visibility toggle ;;
  hide)              set_visibility hide ;;
  show)              set_visibility show ;;
  *)
    echo "Usage: omarchy-bar-toggle [visibility|hide|show|toggle|quickshell|status]" >&2
    exit 1
    ;;
esac
