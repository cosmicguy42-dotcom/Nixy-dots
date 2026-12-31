CONFIG_DIR="${QS_CONFIG_PATH:-$HOME/.config/quickshell}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/quickshell"
LOG_FILE="$STATE_DIR/quickshell-bar.log"
UNIT="quickshell-bar.service"
UID_NUM="$(id -u)"

# Ensure Nix store runtimeInputs, per-user profile, and system profile precede ~/.local/bin
_clean_path=""
IFS=':' read -r -a _path_parts <<< "${PATH:-}"
for _p in "${_path_parts[@]}"; do
    [ -z "$_p" ] && continue
    [ "$_p" = "$HOME/.local/bin" ] && continue
    _clean_path="${_clean_path:+$_clean_path:}$_p"
done
export PATH="${_clean_path:+$_clean_path:}/etc/profiles/per-user/${USER:-$(id -un)}/bin:/run/current-system/sw/bin:$HOME/.local/bin"
unset _clean_path _path_parts _p

export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi

detect_wayland() {
    if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]; then
        return 0
    fi
    local s b
    for s in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
        [ -S "$s" ] || continue
        b="$(basename "$s")"
        case "$b" in
            *.lock|*-awww-daemon*|*-swww*) continue ;;
        esac
        export WAYLAND_DISPLAY="$b"
        return 0
    done
    return 1
}

get_pids() {
    local p c
    while read -r p; do
        [ -z "$p" ] || [ "$p" = "$$" ] && continue
        c="$(tr '\0' ' ' < "/proc/$p/cmdline" 2>/dev/null || true)"
        case "$c" in
            *quickshell-bar*|*"quickshell list"*|*"quickshell log"*|*"quickshell kill"*|*"quickshell ipc"*|*wallpaper-picker*) continue ;;
            *"$CONFIG_DIR"*|*"/.config/quickshell"*) printf '%s\n' "$p" ;;
        esac
    done < <(pgrep -u "$UID_NUM" -f '(^|/)(\.quickshell-wrapped|quickshell)( |$)' 2>/dev/null || true)
}

cmd_stop() {
    systemctl --user stop "$UNIT" >/dev/null 2>&1 || true
    systemctl --user reset-failed "$UNIT" >/dev/null 2>&1 || true
    local p i=0
    for p in $(get_pids); do
        kill -TERM "$p" 2>/dev/null || true
    done
    while [ -n "$(get_pids)" ] && [ "$i" -lt 20 ]; do
        i=$((i + 1))
        sleep 0.1
    done
    for p in $(get_pids); do
        kill -KILL "$p" 2>/dev/null || true
    done
    echo "quickshell-bar: stopped"
}

cmd_start() {
    pkill -u "$UID_NUM" -x '(\.waybar-wrapped|waybar)' 2>/dev/null || true
    local pids i=0 qb
    pids="$(get_pids)"
    if [ -n "$pids" ]; then
        echo "quickshell-bar: already running (pid: $(printf '%s' "$pids" | tr '\n' ' '))"
        return 0
    fi
    detect_wayland || { echo "quickshell-bar: no active Wayland socket in $XDG_RUNTIME_DIR" >&2; return 1; }
    mkdir -p "$STATE_DIR"
    : > "$LOG_FILE"
    qb="$(command -v quickshell)"
    if command -v systemd-run >/dev/null 2>&1 && systemctl --user is-system-running >/dev/null 2>&1; then
        systemctl --user reset-failed "$UNIT" >/dev/null 2>&1 || true
        systemd-run --user --unit="$UNIT" --collect --quiet \
            --setenv="HOME=$HOME" \
            --setenv="PATH=$PATH" \
            --setenv="XDG_RUNTIME_DIR=$XDG_RUNTIME_DIR" \
            --setenv="WAYLAND_DISPLAY=$WAYLAND_DISPLAY" \
            --setenv="DBUS_SESSION_BUS_ADDRESS=${DBUS_SESSION_BUS_ADDRESS:-}" \
            --property="Restart=on-failure" \
            --property="RestartSec=1" \
            --property="StandardOutput=append:$LOG_FILE" \
            --property="StandardError=append:$LOG_FILE" \
            "$qb" --no-color -p "$CONFIG_DIR"
    else
        setsid -f "$qb" -d --no-color -p "$CONFIG_DIR" >>"$LOG_FILE" 2>&1 </dev/null
    fi
    while [ -z "$(get_pids)" ] && [ "$i" -lt 15 ]; do
        i=$((i + 1))
        sleep 0.1
    done
    sleep 0.3
    pids="$(get_pids)"
    if [ -z "$pids" ]; then
        cat "$LOG_FILE" >&2 || true
        return 1
    fi
    echo "quickshell-bar: started on $WAYLAND_DISPLAY (pid: $(printf '%s' "$pids" | tr '\n' ' '))"
}

ensure_running() {
    detect_wayland || true
    if [ -z "$(get_pids)" ]; then
        cmd_start >/dev/null 2>&1 || true
    fi
}

normalize_island_mode() {
    local raw="${1:-hub}"
    raw="${raw,,}"
    case "$raw" in
        ""|hub|control|island) printf 'hub' ;;
        sound|media|music|audio|volume) printf 'sound' ;;
        walls|wall|wallpaper|wallpapers) printf 'walls' ;;
        theme|themes|icons|appearance) printf 'theme' ;;
        network|net) printf 'network' ;;
        wifi|wlan) printf 'wifi' ;;
        bt|bluetooth) printf 'bt' ;;
        resting|close|closed|collapse|collapsed|none) printf 'resting' ;;
        *) printf 'hub' ;;
    esac
}

cmd_spotlight() {
    local sub="${1:-toggle}"
    ensure_running
    case "$sub" in
        open|show) quickshell ipc -p "$CONFIG_DIR" call spotlight open ;;
        close|hide) quickshell ipc -p "$CONFIG_DIR" call spotlight close ;;
        state|status) quickshell ipc -p "$CONFIG_DIR" call spotlight state ;;
        *) quickshell ipc -p "$CONFIG_DIR" call spotlight toggle ;;
    esac
}

cmd_island() {
    local sub="${1:-hub}"
    ensure_running
    case "$sub" in
        open|show)
            quickshell ipc -p "$CONFIG_DIR" call island open "$(normalize_island_mode "${2:-hub}")"
            ;;
        toggle)
            quickshell ipc -p "$CONFIG_DIR" call island toggleMode "$(normalize_island_mode "${2:-hub}")"
            ;;
        close|hide|resting)
            quickshell ipc -p "$CONFIG_DIR" call island close
            ;;
        state|status)
            quickshell ipc -p "$CONFIG_DIR" call island state
            ;;
        cava|push-cava)
            quickshell ipc -p "$CONFIG_DIR" call island pushCavaFrame "${2:-0;0;0;0;0;0;}"
            ;;
        *)
            quickshell ipc -p "$CONFIG_DIR" call island toggleMode "$(normalize_island_mode "$sub")"
            ;;
    esac
}

cmd_compact() {
    local sub="${1:-sound}"
    ensure_running
    case "$sub" in
        open|show)
            quickshell ipc -p "$CONFIG_DIR" call island open "$(normalize_island_mode "${2:-sound}")"
            ;;
        toggle)
            quickshell ipc -p "$CONFIG_DIR" call island toggleMode "$(normalize_island_mode "${2:-sound}")"
            ;;
        close|hide|resting)
            quickshell ipc -p "$CONFIG_DIR" call island close
            ;;
        state|status)
            quickshell ipc -p "$CONFIG_DIR" call island state
            ;;
        *)
            quickshell ipc -p "$CONFIG_DIR" call island toggleMode "$(normalize_island_mode "$sub")"
            ;;
    esac
}

cmd_osd() {
    local sub="${1:-state}"
    ensure_running
    case "$sub" in
        close|hide) quickshell ipc -p "$CONFIG_DIR" call osd close ;;
        state|status) quickshell ipc -p "$CONFIG_DIR" call osd state ;;
        show|trigger) quickshell ipc -p "$CONFIG_DIR" call osd trigger "${2:-{}}" ;;
        *) quickshell ipc -p "$CONFIG_DIR" call osd trigger "$sub" ;;
    esac
}

case "${1:-start}" in
    start) cmd_start ;;
    stop) cmd_stop ;;
    restart) cmd_stop >/dev/null; cmd_start ;;
    status)
        pids="$(get_pids)"
        theme="$(grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "$CONFIG_DIR/colors.json" 2>/dev/null | head -n1 | cut -d'"' -f4 || true)"
        detect_wayland || true
        printf 'quickshell-bar: %s\n  pids   : %s\n  display: %s\n  config : %s\n  theme  : %s\n  log    : %s\n' \
            "$([ -n "$pids" ] && echo running || echo stopped)" \
            "$(printf '%s' "$pids" | tr '\n' ' ')" \
            "${WAYLAND_DISPLAY:-unknown}" \
            "$CONFIG_DIR" \
            "${theme:-tokyo-night}" \
            "$LOG_FILE"
        [ -n "$pids" ]
        ;;
    reload-theme)
        detect_wayland || true
        quickshell ipc -p "$CONFIG_DIR" call theme reload
        ;;
    spotlight|toggle-spotlight)
        shift || true
        cmd_spotlight "$@"
        ;;
    island|toggle-island)
        shift || true
        cmd_island "$@"
        ;;
    compact)
        shift || true
        cmd_compact "$@"
        ;;
    osd)
        shift || true
        cmd_osd "$@"
        ;;
    toggle-visibility|toggle-bar)
        ensure_running
        quickshell ipc -p "$CONFIG_DIR" call bar toggleVisible
        ;;
    show-bar|hide-bar)
        ensure_running
        quickshell ipc -p "$CONFIG_DIR" call bar setVisible "$([ "$1" = "show-bar" ] && echo true || echo false)"
        ;;
    *)
        echo "Usage: quickshell-bar {start|stop|restart|status|reload-theme|spotlight|toggle-spotlight|island|toggle-island|compact|osd|toggle-visibility}" >&2
        if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
            exit 0
        fi
        exit 2
        ;;
esac
