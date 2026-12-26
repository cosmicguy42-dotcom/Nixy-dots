export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-toggle-gaps — Toggle Zen 0-Gaps Mode (Hyprland & MangoWC)
# State: $HOME/.local/state/omarchy/toggles/no-gaps
# ==============================================================================

TOGGLE_DIR="$HOME/.local/state/omarchy/toggles"
STATE_FILE="$TOGGLE_DIR/no-gaps"
mkdir -p "$TOGGLE_DIR"

enable_no_gaps() {
  touch "$STATE_FILE"
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl --batch "keyword general:gaps_in 0; keyword general:gaps_out 0; keyword general:border_size 0" >/dev/null 2>&1 || true
  elif pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
    mmsg dispatch set_gaps,0 >/dev/null 2>&1 || true
  fi
  omarchy-osd -i "gaps" -m "Zen Mode: No Gaps"
}

disable_no_gaps() {
  rm -f "$STATE_FILE"
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl --batch "keyword general:gaps_in 3; keyword general:gaps_out 6; keyword general:border_size 2" >/dev/null 2>&1 || true
  elif pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
    mmsg dispatch reload_config >/dev/null 2>&1 || true
  fi
  omarchy-osd -i "gaps" -m "Gaps: Restored"
}

case "${1:-toggle}" in
  --status|status)
    if [ -f "$STATE_FILE" ]; then echo "no-gaps"; else echo "normal"; fi
    ;;
  --on|on)   enable_no_gaps ;;
  --off|off) disable_no_gaps ;;
  toggle|"")
    if [ -f "$STATE_FILE" ]; then
      disable_no_gaps
    else
      enable_no_gaps
    fi
    ;;
  *)
    echo "Usage: omarchy-toggle-gaps [toggle|--on|--off|--status]" >&2
    exit 1
    ;;
esac
