export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-monitor-scale — Fractional Display Scale Stepper & Picker (Wayland)
# Scales: 1, 1.2, 1.25, 1.5, 1.75, 2 (supports Hyprland & wlr-randr/MangoWC)
# ==============================================================================

SCALES=("1" "1.2" "1.25" "1.5" "1.75" "2")
HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

get_current_scale() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl monitors -j 2>/dev/null | jq -r '(map(select(.focused == true))[0] // .[0]) | "\(.name)\t\(.scale // 1)"'
    return 0
  fi
  if command -v wlr-randr >/dev/null 2>&1; then
    wlr-randr --json 2>/dev/null | jq -r '.[0] | "\(.name)\t\(.scale // 1)"' && return 0
  fi
  printf 'eDP-1\t1.2\n'
}

normalize_scale() {
  awk -v s="$1" 'BEGIN { printf "%g", s + 0 }'
}

apply_scale() {
  local target="$1"
  local mon _cur_scale
  IFS=$'\t' read -r mon _cur_scale < <(get_current_scale)
  [ -n "$mon" ] || mon="eDP-1"

  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl keyword monitor "${mon},preferred,auto,${target}" >/dev/null 2>&1 || true
  elif command -v wlr-randr >/dev/null 2>&1; then
    wlr-randr --output "$mon" --scale "$target" >/dev/null 2>&1 || true
  fi

  omarchy-osd -i "brightness" -m "Scale (${mon}): ${target}x" 2>/dev/null || true
  printf '%s\n' "$target"
}

step_scale() {
  local dir="$1"
  local _mon cur
  IFS=$'\t' read -r _mon cur < <(get_current_scale)
  cur="$(normalize_scale "${cur:-1.2}")"

  local idx=0 i best_diff=999 diff
  for i in "${!SCALES[@]}"; do
    diff="$(awk -v a="$cur" -v b="${SCALES[$i]}" 'BEGIN { d = a - b; if (d < 0) d = -d; print d }')"
    if awk -v d="$diff" -v b="$best_diff" 'BEGIN { exit !(d < b) }'; then
      best_diff="$diff"
      idx="$i"
    fi
  done

  local next_idx=$(( idx + dir ))
  [ "$next_idx" -lt 0 ] && next_idx=0
  [ "$next_idx" -ge "${#SCALES[@]}" ] && next_idx=$(( ${#SCALES[@]} - 1 ))
  apply_scale "${SCALES[$next_idx]}"
}

menu_scale() {
  local from_hub=0
  [ "${1:-}" = "--from-hub" ] && from_hub=1

  if [ "$from_hub" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
    exit 0
  fi
  local _mon cur chosen rc=0
  IFS=$'\t' read -r _mon cur < <(get_current_scale)
  cur="$(normalize_scale "${cur:-1.2}")"

  local lines=() sel_idx=0 i s
  for i in "${!SCALES[@]}"; do
    s="${SCALES[$i]}"
    if [ "$s" = "$cur" ]; then
      lines+=("●  ${s}x")
      sel_idx="$i"
    else
      lines+=("   ${s}x")
    fi
  done

  local args=(
    -dmenu -i -no-custom -p "  Scale" -selected-row "$sel_idx"
    -kb-move-char-back "Control+b"
    -kb-move-char-forward "Control+f"
    -kb-accept-entry "Return,KP_Enter,Right"
    -kb-custom-1 "Left"
  )
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")

  chosen="$(printf '%s\n' "${lines[@]}" | rofi "${args[@]}")" || rc=$?
  if [ "$rc" -eq 10 ]; then
    [ "$from_hub" -eq 1 ] && exit 10
    exit 0
  elif [ "$rc" -ne 0 ]; then
    exit 0
  fi
  chosen="$(sed 's/^[●[:space:]]*//; s/x$//' <<<"$chosen")"
  [ -n "$chosen" ] && apply_scale "$chosen"
}

case "${1:-current}" in
  up)      step_scale 1 ;;
  down)    step_scale -1 ;;
  set)     shift; apply_scale "${1:-1.2}" ;;
  menu)    shift; menu_scale "${1:-}" ;;
  current) get_current_scale | cut -f2 ;;
  *)
    echo "Usage: omarchy-monitor-scale {up|down|set <scale>|menu|current}" >&2
    exit 1
    ;;
esac
