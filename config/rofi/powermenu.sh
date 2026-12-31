#!/usr/bin/env bash
set -euo pipefail

UID_NUM="$(id -u)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
if [ -z "${MANGO_INSTANCE_SIGNATURE:-}" ]; then
  for _ms in "$XDG_RUNTIME_DIR"/mango-[0-9]*.sock; do
    [ -S "$_ms" ] || continue
    _mpid="${_ms##*/mango-}"; _mpid="${_mpid%.sock}"
    if [[ "$_mpid" =~ ^[0-9]+$ ]] && kill -0 "$_mpid" 2>/dev/null; then
      export MANGO_INSTANCE_SIGNATURE="$_ms"
      break
    fi
  done
  unset _ms _mpid
fi

# Toggle off if rofi is already open
if pkill -u "$UID_NUM" -x '\.?rofi(-unwrapped|-wrapped)?'; then
  exit 0
fi

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
ICON_THEME="Maxy-Mono-Blue"
if [ -f "$STATE_DIR/icon-theme" ]; then
  _it="$(tr -d '[:space:]' < "$STATE_DIR/icon-theme" || true)"
  [ -n "$_it" ] && ICON_THEME="$_it"
elif [ -f "$STATE_DIR/icon-variant" ]; then
  case "$(tr -d '[:space:]' < "$STATE_DIR/icon-variant" || true)" in
    dark|Maxy-Mono-Dark) ICON_THEME="Maxy-Mono-Dark" ;;
  esac
fi

chosen="$(
  printf '%s\n' \
    "  Lock" \
    "󰍃  Logout" \
    "󰒲  Suspend" \
    "󰑓  Reboot" \
    "󰐥  Shutdown" \
    | rofi -dmenu -i -show-icons -icon-theme "$ICON_THEME" -theme "$HOME/.config/rofi/power-theme.rasi" -p "  Session"
)" || exit 0

case "$chosen" in
  *"Lock")
    omarchy-lock-screen
    ;;
  *"Logout")
    if [ -n "${MANGO_INSTANCE_SIGNATURE:-}" ] || pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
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
