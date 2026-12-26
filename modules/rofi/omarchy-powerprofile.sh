export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-powerprofile — TLP / ACPI / cpufreq Aware Power Profile Switcher
# Works cleanly on NixOS with services.tlp.enable = true (zero PPD bloat!)
# ==============================================================================

STATE_DIR="$HOME/.local/state/omarchy"
STATE_FILE="$STATE_DIR/power-profile"
HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
mkdir -p "$STATE_DIR"

PROFILES=("power-saver" "balanced" "performance")

detect_current() {
  if command -v powerprofilesctl >/dev/null 2>&1; then
    local pp
    pp="$(powerprofilesctl get 2>/dev/null || true)"
    if [ -n "$pp" ]; then
      printf '%s\n' "$pp"
      return 0
    fi
  fi
  if [ -f "$STATE_FILE" ]; then
    local saved
    saved="$(tr -d '[:space:]' < "$STATE_FILE")"
    case "$saved" in
      power-saver|balanced|performance)
        printf '%s\n' "$saved"
        return 0
        ;;
    esac
  fi
  if [ -r /sys/firmware/acpi/platform_profile ]; then
    local acpi
    acpi="$(tr -d '[:space:]' < /sys/firmware/acpi/platform_profile)"
    case "$acpi" in
      low-power|quiet) printf 'power-saver\n'; return 0 ;;
      performance)     printf 'performance\n'; return 0 ;;
      *)               printf 'balanced\n'; return 0 ;;
    esac
  fi
  if [ -r /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference ]; then
    local epp
    epp="$(tr -d '[:space:]' < /sys/devices/system/cpu/cpu0/cpufreq/energy_performance_preference)"
    case "$epp" in
      power)       printf 'power-saver\n'; return 0 ;;
      performance) printf 'performance\n'; return 0 ;;
      *)           printf 'balanced\n'; return 0 ;;
    esac
  fi
  printf 'balanced\n'
}

profile_label() {
  case "$1" in
    power-saver) echo "Power Saver" ;;
    performance) echo "Performance" ;;
    *)           echo "Balanced" ;;
  esac
}

profile_icon() {
  case "$1" in
    power-saver) echo "󰌪" ;;
    performance) echo "󰓅" ;;
    *)           echo "󰊚" ;;
  esac
}

apply_profile() {
  local target="$1"
  case "$target" in
    power-saver|balanced|performance) ;;
    *)
      echo "Unknown profile '$target' (expected: power-saver | balanced | performance)" >&2
      exit 1
      ;;
  esac

  if command -v powerprofilesctl >/dev/null 2>&1; then
    powerprofilesctl set "$target" >/dev/null 2>&1 || true
  fi

  if [ -w /sys/firmware/acpi/platform_profile ]; then
    case "$target" in
      power-saver) printf 'low-power' > /sys/firmware/acpi/platform_profile 2>/dev/null || true ;;
      performance) printf 'performance' > /sys/firmware/acpi/platform_profile 2>/dev/null || true ;;
      balanced)    printf 'balanced' > /sys/firmware/acpi/platform_profile 2>/dev/null || true ;;
    esac
  fi

  local epp_val="balance_performance"
  case "$target" in
    power-saver) epp_val="power" ;;
    performance) epp_val="performance" ;;
  esac
  local f
  for f in /sys/devices/system/cpu/cpu*/cpufreq/energy_performance_preference; do
    if [ -w "$f" ]; then
      printf '%s' "$epp_val" > "$f" 2>/dev/null || true
    fi
  done

  if command -v tlp >/dev/null 2>&1 && command -v sudo >/dev/null 2>&1; then
    case "$target" in
      power-saver) sudo -n tlp bat >/dev/null 2>&1 || true ;;
      performance) sudo -n tlp ac >/dev/null 2>&1 || true ;;
      balanced)    sudo -n tlp start >/dev/null 2>&1 || true ;;
    esac
  fi

  printf '%s\n' "$target" > "$STATE_FILE"
  local label
  label="$(profile_label "$target")"
  omarchy-osd -i "power-profile-${target}" -m "Power: ${label}" 2>/dev/null || true
  printf '%s\n' "$target"
}

cycle_profile() {
  local cur i next_idx=0
  cur="$(detect_current)"
  for i in "${!PROFILES[@]}"; do
    if [ "${PROFILES[$i]}" = "$cur" ]; then
      next_idx=$(( (i + 1) % ${#PROFILES[@]} ))
      break
    fi
  done
  apply_profile "${PROFILES[$next_idx]}"
}

menu_profile() {
  local from_hub=0
  [ "${1:-}" = "--from-hub" ] && from_hub=1

  if [ "$from_hub" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
    exit 0
  fi
  local cur chosen rc=0
  cur="$(detect_current)"
  local lines=() sel_idx=0 i p mark
  for i in "${!PROFILES[@]}"; do
    p="${PROFILES[$i]}"
    mark=" "
    if [ "$p" = "$cur" ]; then
      mark="●"
      sel_idx="$i"
    fi
    lines+=("${mark}  $(profile_icon "$p")  $(profile_label "$p")")
  done

  local args=(
    -dmenu -i -no-custom -p "  Power" -selected-row "$sel_idx"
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
  case "$chosen" in
    *"Power Saver"*) apply_profile "power-saver" ;;
    *"Performance"*) apply_profile "performance" ;;
    *"Balanced"*)    apply_profile "balanced" ;;
  esac
}

case "${1:-status}" in
  list)
    printf '%s\n' "${PROFILES[@]}"
    ;;
  current)
    detect_current
    ;;
  set)
    shift
    apply_profile "${1:-balanced}"
    ;;
  cycle)
    cycle_profile
    ;;
  menu)
    shift
    menu_profile "${1:-}"
    ;;
  status|--status)
    cur="$(detect_current)"
    jq -cn \
      --arg profile "$cur" \
      --arg text "$(profile_icon "$cur")" \
      --arg tooltip "Power Profile: $(profile_label "$cur")" \
      '{profile: $profile, text: $text, tooltip: $tooltip}'
    ;;
  *)
    echo "Usage: omarchy-powerprofile {list|current|set <power-saver|balanced|performance>|cycle|menu|--status}" >&2
    exit 1
    ;;
esac
