export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-osd — Unified Quickshell On-Screen Display Helper (with Dunst fallback)
# Usage: omarchy-osd -i <icon> [-p <0..100>] [-m <message>] [-d <duration_ms>]
# ==============================================================================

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

icon="info"
pct=""
msg=""
dur="1200"
action="show"

while [ $# -gt 0 ]; do
  case "$1" in
    -i|--icon)
      shift
      icon="${1:-info}"
      ;;
    -p|--percent|--value)
      shift
      pct="${1:-}"
      ;;
    -m|--message)
      shift
      msg="${1:-}"
      ;;
    -d|--duration)
      shift
      dur="${1:-1200}"
      ;;
    --close)
      action="close"
      ;;
    --state)
      action="state"
      ;;
    -h|--help|help)
      cat <<'EOF'
Usage: omarchy-osd -i <icon> [-p <0..100>] [-m <message>] [-d <ms>]
       omarchy-osd --close | --state
EOF
      exit 0
      ;;
    *)
      if [ -z "$msg" ]; then
        msg="$1"
      fi
      ;;
  esac
  shift
done

ensure_session_env

if [ "$action" = "close" ]; then
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call -- osd close >/dev/null 2>&1 || true
  fi
  exit 0
fi

if [ "$action" = "state" ]; then
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call -- osd state 2>/dev/null || echo '{"visible":false}'
  else
    echo '{"visible":false}'
  fi
  exit 0
fi

payload="$(
  if [ -n "$pct" ]; then
    jq -cn \
      --arg icon "$icon" \
      --arg message "$msg" \
      --arg value "$pct" \
      --arg max "100" \
      --arg duration "$dur" \
      '{icon: $icon, message: $message, value: $value, max: $max, duration: $duration}'
  else
    jq -cn \
      --arg icon "$icon" \
      --arg message "$msg" \
      --arg max "100" \
      --arg duration "$dur" \
      '{icon: $icon, message: $message, max: $max, duration: $duration}'
  fi
)"

if command -v quickshell >/dev/null 2>&1; then
  out=""
  if out="$(quickshell ipc -p "$HOME/.config/quickshell" call osd trigger "$payload" 2>&1)" || \
     out="$(quickshell ipc -p "$HOME/.config/quickshell" call -- osd show "$payload" 2>&1)"; then
    case "$out" in
      *"target not found"*|*"No running"*|*"error"*|*"Error"*) ;;
      *) exit 0 ;;
    esac
  fi
fi

# Fallback to Dunst notification if Quickshell OSD is not active (unless DND is paused)
if command -v notify-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
  if [ -f "$HOME/.local/state/omarchy/indicators/dnd" ]; then
    exit 0
  fi
  ns_args=(
    -u low
    -t "$dur"
    -a "NixOS OSD"
    -i nix-snowflake
    -h string:x-dunst-stack-tag:omarchy-osd
  )
  if [ -n "$pct" ] && [[ "$pct" =~ ^[0-9]+$ ]]; then
    ns_args+=(-h "int:value:$pct")
  fi
  label="${msg:-$icon}"
  if [ -n "$pct" ] && [ -z "$msg" ]; then
    label="${pct}%"
  fi
  notify-send "${ns_args[@]}" "  $label" >/dev/null 2>&1 || true
fi
