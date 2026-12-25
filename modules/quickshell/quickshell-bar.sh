
CONFIG_DIR="${QS_CONFIG_PATH:-$HOME/.config/quickshell}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
LOG_FILE="$STATE_DIR/quickshell-bar.log"
UNIT_NAME="quickshell-bar.service"
UID_NUM="$(id -u)"
USER_NAME="${USER:-$(id -un)}"

export PATH="$HOME/.local/bin:/etc/profiles/per-user/$USER_NAME/bin:/run/current-system/sw/bin:$PATH"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"

if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi

detect_wayland_display() {
    if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
        return 0
    fi
    local sock base
    for sock in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
        [ -S "$sock" ] || continue
        base="$(basename "$sock")"
        case "$base" in
            *.lock|*-awww-daemon*|*-swww*) continue ;;
        esac
        export WAYLAND_DISPLAY="$base"
        return 0
    done
    return 1
}

get_qs_pids() {
    pgrep -u "$UID_NUM" -f '(^|/)(\.quickshell-wrapped|quickshell)( |$)' 2>/dev/null | while read -r pid; do
        [ "$pid" = "$$" ] && continue
        cmdline="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)"
        case "$cmdline" in
            *quickshell-bar*|*"quickshell list"*|*"quickshell log"*|*"quickshell kill"*|*wallpaper-picker*) continue ;;
            *"$CONFIG_DIR"*|*"/.config/quickshell"*) echo "$pid" ;;
        esac
    done
}

stop_conflicting_bars() {
    local proc
    for proc in waybar .waybar-wrapped; do
        if pgrep -u "$UID_NUM" -x "$proc" >/dev/null 2>&1; then
            pkill -u "$UID_NUM" -x "$proc" 2>/dev/null || true
        fi
    done
    local i=0
    while pgrep -u "$UID_NUM" -x ".waybar-wrapped" >/dev/null 2>&1 || pgrep -u "$UID_NUM" -x "waybar" >/dev/null 2>&1; do
        i=$((i + 1))
        [ "$i" -ge 15 ] && break
        sleep 0.1
    done
}

cmd_stop() {
    if command -v systemctl >/dev/null 2>&1; then
        systemctl --user stop "$UNIT_NAME" >/dev/null 2>&1 || true
        systemctl --user reset-failed "$UNIT_NAME" >/dev/null 2>&1 || true
    fi

    local pids
    pids="$(get_qs_pids || true)"
    if [ -z "$pids" ]; then
        echo "quickshell-bar: stopped"
        return 0
    fi

    for pid in $pids; do
        kill -TERM "$pid" 2>/dev/null || true
    done

    local i=0
    while [ -n "$(get_qs_pids || true)" ]; do
        i=$((i + 1))
        if [ "$i" -ge 20 ]; then
            for pid in $(get_qs_pids || true); do
                kill -KILL "$pid" 2>/dev/null || true
            done
            break
        fi
        sleep 0.1
    done
    echo "quickshell-bar: stopped"
}

cmd_start() {
    stop_conflicting_bars

    local existing
    existing="$(get_qs_pids || true)"
    if [ -n "$existing" ]; then
        echo "quickshell-bar: already running (pid: $(echo "$existing" | tr '\n' ' ' | sed 's/ $//'))"
        return 0
    fi

    if ! detect_wayland_display; then
        echo "quickshell-bar: no active Wayland socket found in $XDG_RUNTIME_DIR" >&2
        return 1
    fi

    mkdir -p "$STATE_DIR"
    : > "$LOG_FILE"

    local qs_bin
    qs_bin="$(command -v quickshell)"

    if command -v systemd-run >/dev/null 2>&1 && systemctl --user is-system-running >/dev/null 2>&1; then
        systemctl --user reset-failed "$UNIT_NAME" >/dev/null 2>&1 || true
        systemd-run --user \
            --unit="$UNIT_NAME" \
            --collect \
            --quiet \
            --setenv="HOME=$HOME" \
            --setenv="PATH=$PATH" \
            --setenv="XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" \
            --setenv="WAYLAND_DISPLAY=$WAYLAND_DISPLAY" \
            --setenv="DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-}" \
            --property="Restart=on-failure" \
            --property="RestartSec=1" \
            --property="StandardOutput=append:$LOG_FILE" \
            --property="StandardError=append:$LOG_FILE" \
            "$qs_bin" --no-color -p "$CONFIG_DIR"
    else
        setsid -f "$qs_bin" -d --no-color -p "$CONFIG_DIR" >>"$LOG_FILE" 2>&1 </dev/null
    fi

    local i=0
    local running=""
    while [ "$i" -lt 15 ]; do
        running="$(get_qs_pids || true)"
        [ -n "$running" ] && break
        i=$((i + 1))
        sleep 0.1
    done

    sleep 0.4
    running="$(get_qs_pids || true)"
    if [ -z "$running" ]; then
        echo "quickshell-bar: failed to stay running; log output:" >&2
        cat "$LOG_FILE" >&2 || true
        return 1
    fi

    echo "quickshell-bar: started on $WAYLAND_DISPLAY (pid: $(echo "$running" | tr '\n' ' ' | sed 's/ $//'))"
}

cmd_restart() {
    cmd_stop >/dev/null
    cmd_start
}

cmd_status() {
    local pids
    pids="$(get_qs_pids || true)"
    local theme_info="tokyo-night (fallback)"
    for cf in "$HOME/.config/quickshell/colors.json" "$HOME/.cache/theme/colors.json" "$HOME/.config/omarchy/current/colors.json"; do
        if [ -s "$cf" ]; then
            theme_info="$(grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "$cf" | head -n1 | cut -d'"' -f4 || echo "dynamic")"
            [ -n "$theme_info" ] || theme_info="dynamic"
            break
        fi
    done

    if [ -n "$pids" ]; then
        detect_wayland_display || true
        echo "quickshell-bar: running"
        echo "  pids   : $(echo "$pids" | tr '\n' ' ' | sed 's/ $//')"
        echo "  display: ${WAYLAND_DISPLAY:-unknown}"
        echo "  config : $CONFIG_DIR"
        echo "  theme  : $theme_info"
        echo "  log    : $LOG_FILE"
        return 0
    else
        echo "quickshell-bar: stopped"
        echo "  config : $CONFIG_DIR"
        echo "  theme  : $theme_info"
        echo "  log    : $LOG_FILE"
        return 1
    fi
}

case "${1:-start}" in
    start)        cmd_start ;;
    stop)         cmd_stop ;;
    restart)      cmd_restart ;;
    status)       cmd_status ;;
    reload-theme) detect_wayland_display || true; quickshell ipc -p "$CONFIG_DIR" call theme reload ;;
    -h|--help|help)
        echo "Usage: quickshell-bar {start|stop|restart|status}"
        ;;
    *)
        echo "Unknown command: $1" >&2
        echo "Usage: quickshell-bar {start|stop|restart|status}" >&2
        exit 2
        ;;
esac
