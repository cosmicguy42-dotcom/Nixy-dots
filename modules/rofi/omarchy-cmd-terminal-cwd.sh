export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-cmd-terminal-cwd — Print Focused Terminal's Active Working Directory
# Used by Super+Alt+Return to spawn a sibling terminal in the current directory.
# ==============================================================================

find_shell_cwd_from_pid() {
  local root_pid="$1"
  [ -n "$root_pid" ] && [ -d "/proc/$root_pid" ] || return 1

  local child grandchild cwd
  for child in $(cat "/proc/$root_pid/task/"*/children 2>/dev/null || true); do
    for grandchild in $(cat "/proc/$child/task/"*/children 2>/dev/null || true); do
      cwd="$(readlink -f "/proc/$grandchild/cwd" 2>/dev/null || true)"
      if [ -n "$cwd" ] && [ -d "$cwd" ]; then
        printf '%s\n' "$cwd"
        return 0
      fi
    done
    cwd="$(readlink -f "/proc/$child/cwd" 2>/dev/null || true)"
    if [ -n "$cwd" ] && [ -d "$cwd" ]; then
      printf '%s\n' "$cwd"
      return 0
    fi
  done

  cwd="$(readlink -f "/proc/$root_pid/cwd" 2>/dev/null || true)"
  if [ -n "$cwd" ] && [ -d "$cwd" ]; then
    printf '%s\n' "$cwd"
    return 0
  fi
  return 1
}

WIN_PID=""
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
  WIN_PID="$(hyprctl activewindow -j 2>/dev/null | jq -r '.pid // empty' || true)"
elif pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
  WIN_PID="$(mmsg get focusing-client 2>/dev/null | jq -r '.pid // empty' || true)"
fi

if [ -n "$WIN_PID" ] && find_shell_cwd_from_pid "$WIN_PID"; then
  exit 0
fi

printf '%s\n' "$HOME"
