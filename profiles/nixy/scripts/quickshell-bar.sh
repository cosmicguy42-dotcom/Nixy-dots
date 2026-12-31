CONFIG_DIR="${QS_CONFIG_PATH:-$HOME/.config/quickshell}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
LOG_FILE="$STATE_DIR/quickshell-bar.log"
UNIT="quickshell-bar.service"
UID_NUM="$(id -u)"
export PATH="$HOME/.local/bin:/etc/profiles/per-user/${USER:-$(id -un)}/bin:/run/current-system/sw/bin:$PATH"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
detect_wayland() { [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && return 0
    local s b
    for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
        [ -S "$s" ] || continue; b="$(basename "$s")"
        case "$b" in *.lock|*-awww-daemon*|*-swww*) continue ;; esac
        export WAYLAND_DISPLAY="$b"; return 0; done
    return 1; }
get_pids() { local p c
    while read -r p; do
        [ -z "$p" ] || [ "$p" = "$$" ] && continue
        c="$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null || true)"
        case "$c" in *quickshell-bar*|*"quickshell list"*|*"quickshell log"*|*"quickshell kill"*|*"quickshell ipc"*|*wallpaper-picker*) continue ;; *"$CONFIG_DIR"*|*"/.config/quickshell"*) printf '%s\n' "$p" ;; esac
    done < <(pgrep -u "$UID_NUM" -f '(^|/)(\.quickshell-wrapped|quickshell)( |$)' 2>/dev/null || true); }
cmd_stop() {
    systemctl --user stop "$UNIT" >/dev/null 2>&1 || true; systemctl --user reset-failed "$UNIT" >/dev/null 2>&1 || true
    local p i=0; for p in $(get_pids); do kill -TERM "$p" 2>/dev/null || true; done
    while [ -n "$(get_pids)" ] && [ "$i" -lt 20 ]; do i=$((i + 1)); sleep 0.1; done
    for p in $(get_pids); do kill -KILL "$p" 2>/dev/null || true; done; echo "quickshell-bar: stopped"; }
cmd_start() { pkill -u "$UID_NUM" -x '(\.waybar-wrapped|waybar)' 2>/dev/null || true
    local pids i=0 qb; pids="$(get_pids)"
    [ -z "$pids" ] || { echo "quickshell-bar: already running (pid: $(printf '%s' "$pids" | tr '\n' ' '))"; return 0; }
    detect_wayland || { echo "quickshell-bar: no active Wayland socket in $XDG_RUNTIME_DIR" >&2; return 1; }
    mkdir -p "$STATE_DIR"; : > "$LOG_FILE"; qb="$(command -v quickshell)"
    if command -v systemd-run >/dev/null 2>&1 && systemctl --user is-system-running >/dev/null 2>&1; then
        systemctl --user reset-failed "$UNIT" >/dev/null 2>&1 || true
        systemd-run --user --unit="$UNIT" --collect --quiet --setenv="HOME=$HOME" --setenv="PATH=$PATH" --setenv="XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" --setenv="WAYLAND_DISPLAY=$WAYLAND_DISPLAY" --setenv="DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-}" --property="Restart=on-failure" --property="RestartSec=1" --property="StandardOutput=append:$LOG_FILE" --property="StandardError=append:$LOG_FILE" "$qb" --no-color -p "$CONFIG_DIR"
    else
        setsid -f "$qb" -d --no-color -p "$CONFIG_DIR" >>"$LOG_FILE" 2>&1 </dev/null; fi
    while [ -z "$(get_pids)" ] && [ "$i" -lt 15 ]; do i=$((i + 1)); sleep 0.1; done
    sleep 0.3; pids="$(get_pids)"; [ -n "$pids" ] || { cat "$LOG_FILE" >&2 || true; return 1; }
    echo "quickshell-bar: started on $WAYLAND_DISPLAY (pid: $(printf '%s' "$pids" | tr '\n' ' '))"; }
case "${1:-start}" in
    start) cmd_start ;; stop) cmd_stop ;; restart) cmd_stop >/dev/null; cmd_start ;;
    status) pids="$(get_pids)"; theme="$(grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "$CONFIG_DIR/colors.json" 2>/dev/null | head -n1 | cut -d'"' -f4 || true)"; detect_wayland || true; printf 'quickshell-bar: %s\n  pids   : %s\n  display: %s\n  config : %s\n  theme  : %s\n  log    : %s\n' "$([ -n "$pids" ] && echo running || echo stopped)" "$(printf '%s' "$pids" | tr '\n' ' ')" "${WAYLAND_DISPLAY:-unknown}" "$CONFIG_DIR" "${theme:-tokyo-night}" "$LOG_FILE"; [ -n "$pids" ] ;;
    reload-theme) detect_wayland || true; quickshell ipc -p "$CONFIG_DIR" call theme reload ;;
    *) echo "Usage: quickshell-bar {start|stop|restart|status|reload-theme}" >&2; [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ] || exit 2 ;;
esac
