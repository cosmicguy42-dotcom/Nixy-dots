#!/usr/bin/env bash
set -euo pipefail

# Toggle off if rofi is already open
if pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?'; then
  exit 0
fi

chosen="$(
  printf '%s\n' \
    "  Lock" \
    "󰍃  Logout" \
    "󰒲  Suspend" \
    "󰑓  Reboot" \
    "󰐥  Shutdown" \
    | rofi -dmenu -i -theme "$HOME/.config/rofi/power-theme.rasi" -p "  Session"
)" || exit 0

case "$chosen" in
  *"Lock")
    omarchy-lock
    ;;
  *"Logout")
    if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
      mmsg dispatch quit
    elif [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
      hyprctl dispatch exit
    elif command -v niri >/dev/null 2>&1 && [ -n "${NIRI_SOCKET:-}" ]; then
      niri msg action quit -s
    else
      loginctl terminate-user "${USER:-$(id -un)}"
    fi
    ;;
  *"Suspend")
    systemctl suspend
    ;;
  *"Reboot")
    systemctl reboot
    ;;
  *"Shutdown")
    systemctl poweroff
    ;;
esac
