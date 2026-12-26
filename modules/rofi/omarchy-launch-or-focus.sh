export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-launch-or-focus — Focus Existing Window by Class/Title or Launch App
# Usage: omarchy-launch-or-focus <regex-pattern> [<launch-cmd> [args...]]
# ==============================================================================

PATTERN="${1:-}"
if [ -z "$PATTERN" ]; then
  echo "Usage: omarchy-launch-or-focus <pattern> [<command> [args...]]" >&2
  exit 1
fi
shift
if [ $# -eq 0 ]; then
  set -- "$PATTERN"
fi

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
  ADDR="$(
    hyprctl clients -j 2>/dev/null | jq -r --arg pat "$PATTERN" '
      map(select(
        ((.class // "") | test($pat; "i")) or
        ((.initialClass // "") | test($pat; "i")) or
        ((.title // "") | test($pat; "i"))
      ))[0].address // empty
    ' || true
  )"
  if [ -n "$ADDR" ]; then
    hyprctl dispatch focuswindow "address:$ADDR" >/dev/null 2>&1 || true
    exit 0
  fi
fi

nohup "$@" >/dev/null 2>&1 &
