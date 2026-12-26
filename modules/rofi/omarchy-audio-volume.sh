export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-audio-volume — PipeWire Volume & Microphone Controller with OSD
# Usage: omarchy-audio-volume {raise|lower|mute-toggle|mic-mute|+N|-N|status}
# ==============================================================================

refresh_indicators() {
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true
  fi
}

read_sink_state() {
  local raw pct muted=0
  raw="$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.00')"
  if [[ "$raw" == *"[MUTED]"* ]]; then
    muted=1
  fi
  pct="$(awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\.[0-9]+)?$/){printf "%d", ($i*100)+0.5; exit}}' <<<"$raw")"
  printf '%s %s\n' "${pct:-0}" "$muted"
}

read_source_state() {
  local raw pct muted=0
  raw="$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null || echo 'Volume: 0.00')"
  if [[ "$raw" == *"[MUTED]"* ]]; then
    muted=1
  fi
  pct="$(awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\.[0-9]+)?$/){printf "%d", ($i*100)+0.5; exit}}' <<<"$raw")"
  printf '%s %s\n' "${pct:-0}" "$muted"
}

show_sink_osd() {
  local pct muted icon
  read -r pct muted < <(read_sink_state)
  if [ "$muted" -eq 1 ] || [ "$pct" -le 0 ]; then
    icon="volume-muted"
    omarchy-osd -i "$icon" -p 0 -m "Muted"
  else
    if [ "$pct" -lt 34 ]; then
      icon="volume-low"
    elif [ "$pct" -lt 67 ]; then
      icon="volume-medium"
    else
      icon="volume-high"
    fi
    omarchy-osd -i "$icon" -p "$pct" -m "${pct}%"
  fi
}

show_mic_osd() {
  local pct muted
  read -r pct muted < <(read_source_state)
  if [ "$muted" -eq 1 ]; then
    omarchy-osd -i "microphone-muted" -m "Microphone: Muted"
  else
    omarchy-osd -i "microphone" -m "Microphone: ${pct}%"
  fi
}

cmd="${1:-status}"
case "$cmd" in
  raise|up)
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
    wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 1%+ >/dev/null 2>&1 || true
    show_sink_osd
    refresh_indicators
    ;;
  lower|down)
    wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%- >/dev/null 2>&1 || true
    show_sink_osd
    refresh_indicators
    ;;
  +[0-9]*)
    step="${cmd#+}"
    step="${step%%%}"
    wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null 2>&1 || true
    wpctl set-volume @DEFAULT_AUDIO_SINK@ "${step}%+" -l 1.0 >/dev/null 2>&1 || true
    show_sink_osd
    refresh_indicators
    ;;
  -[0-9]*)
    step="${cmd#-}"
    step="${step%%%}"
    wpctl set-volume @DEFAULT_AUDIO_SINK@ "${step}%-" >/dev/null 2>&1 || true
    show_sink_osd
    refresh_indicators
    ;;
  mute|mute-toggle)
    wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle >/dev/null 2>&1 || true
    show_sink_osd
    refresh_indicators
    ;;
  mic-mute|source-mute)
    wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle >/dev/null 2>&1 || true
    show_mic_osd
    refresh_indicators
    ;;
  status|--status)
    read -r pct muted < <(read_sink_state)
    read -r mpct mmuted < <(read_source_state)
    muted_bool="false"
    mmuted_bool="false"
    [ "$muted" -eq 1 ] && muted_bool="true"
    [ "$mmuted" -eq 1 ] && mmuted_bool="true"
    jq -cn \
      --argjson volume "$pct" \
      --argjson muted "$muted_bool" \
      --argjson mic_volume "$mpct" \
      --argjson mic_muted "$mmuted_bool" \
      '{volume: $volume, muted: $muted, mic_volume: $mic_volume, mic_muted: $mic_muted}'
    ;;
  *)
    echo "Usage: omarchy-audio-volume {raise|lower|mute-toggle|mic-mute|+N|-N|status}" >&2
    exit 1
    ;;
esac
