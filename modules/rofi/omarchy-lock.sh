export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-lock — Reset Keyboard Layout to Primary (US) & Lock Session (hyprlock)
# ==============================================================================

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
  hyprctl switchxkblayout all 0 >/dev/null 2>&1 || true
fi

if pidof hyprlock >/dev/null 2>&1; then
  exit 0
fi

exec hyprlock
