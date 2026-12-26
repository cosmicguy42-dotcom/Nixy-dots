export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-keybinds — Searchable Compositor Keybindings Cheatsheet (Ctrl+Alt+K)
# Dynamically parses active Hyprland (~/.config/hypr/hyprland.conf) or
# MangoWC (~/.config/mango/config.conf) keybindings into a clean Rofi popup.
# ==============================================================================

HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

parse_hypr_binds() {
  local conf="$HOME/.config/hypr/hyprland.conf"
  [ -f "$conf" ] || return 0
  awk -F'=' '
    /^[[:space:]]*bind[a-z]*[[:space:]]*=/ {
      rhs = substr($0, index($0, "=") + 1)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", rhs)
      n = split(rhs, parts, ",")
      if (n >= 3) {
        mod = parts[1]; key = parts[2]; disp = parts[3]
        arg = ""
        for (i = 4; i <= n; i++) {
          arg = arg (i > 4 ? "," : "") parts[i]
        }
        gsub(/\$mainMod|\$mod/, "SUPER", mod)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", mod)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", key)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", disp)
        gsub(/^[[:space:]]+|[[:space:]]+$/, "", arg)
        combo = (mod != "" ? mod " + " key : key)
        action = (arg != "" ? disp " " arg : disp)
        printf "%-28s  →  %s\n", combo, action
      }
    }
  ' "$conf"
}

parse_mango_binds() {
  local conf="$HOME/.config/mango/config.conf"
  [ -f "$conf" ] || return 0
  awk '
    /^bind[a-z]*=/ {
      line = substr($0, index($0, "=") + 1)
      n = split(line, parts, ",")
      if (n >= 3) {
        mod = parts[1]; key = parts[2]; disp = parts[3]
        arg = ""
        for (i = 4; i <= n; i++) {
          arg = arg (i > 4 ? "," : "") parts[i]
        }
        combo = (mod == "NONE" || mod == "" ? key : mod " + " key)
        action = (arg != "" ? disp ": " arg : disp)
        printf "%-28s  →  %s\n", combo, action
      }
    }
  ' "$conf"
}

MODE="auto"
PRINT_ONLY=0
FROM_HUB=0
for arg in "$@"; do
  case "$arg" in
    --hypr)     MODE="hypr" ;;
    --mango)    MODE="mango" ;;
    --list)     PRINT_ONLY=1 ;;
    --from-hub) FROM_HUB=1 ;;
  esac
done

WM_LABEL="MangoWC"
if [ "$MODE" = "hypr" ] || { [ "$MODE" = "auto" ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; }; then
  WM_LABEL="Hyprland"
  ENTRIES="$(parse_hypr_binds)"
else
  WM_LABEL="MangoWC"
  ENTRIES="$(parse_mango_binds)"
fi

if [ "$PRINT_ONLY" -eq 1 ]; then
  printf '%s\n' "$ENTRIES"
  exit 0
fi

if [ "$FROM_HUB" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
  pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
  exit 0
fi

args=(
  -dmenu -i -no-custom -p "  $WM_LABEL Keybinds"
  -kb-move-char-back "Control+b"
  -kb-move-char-forward "Control+f"
  -kb-accept-entry "Return,KP_Enter,Right"
  -kb-custom-1 "Left"
)
[ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI" -theme-str 'window { width: 460px; } listview { lines: 10; }')

rc=0
CHOSEN="$(printf '%s\n' "$ENTRIES" | rofi "${args[@]}")" || rc=$?
if [ "$rc" -eq 10 ]; then
  [ "$FROM_HUB" -eq 1 ] && exit 10
  exit 0
elif [ "$rc" -ne 0 ]; then
  exit 0
fi
if [ -n "$CHOSEN" ] && command -v wl-copy >/dev/null 2>&1; then
  COMBO="${CHOSEN%%  →*}"
  printf '%s' "$COMBO" | wl-copy || true
fi
