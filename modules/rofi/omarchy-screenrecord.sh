export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-screenrecord — Region/Fullscreen Screen Recording (+ Desktop/Mic Audio)
# Supports: region | desktop-audio | both-audio | fullscreen | --stop | --status
# ==============================================================================

UID_NUM="$(id -u)"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}"
DIR="${OMARCHY_SCREENRECORD_DIR:-$HOME/Videos/Screencasts}"
STATE_FILE="$HOME/.cache/omarchy-recording-file"
MODULES_FILE="$XDG_RUNTIME_DIR/omarchy-rec-modules"
mkdir -p "$DIR" "$HOME/.cache"

refresh_indicators() {
  if command -v quickshell >/dev/null 2>&1; then
    quickshell ipc -p "$HOME/.config/quickshell" call indicators refresh >/dev/null 2>&1 || true
  fi
}

cleanup_audio_modules() {
  if [ -f "$MODULES_FILE" ] && command -v pactl >/dev/null 2>&1; then
    local mod_id
    while IFS= read -r mod_id; do
      [ -n "$mod_id" ] && pactl unload-module "$mod_id" >/dev/null 2>&1 || true
    done < <(tac "$MODULES_FILE" 2>/dev/null || cat "$MODULES_FILE")
  fi
  rm -f "$MODULES_FILE"
}

is_recording() {
  pgrep -u "$UID_NUM" -x '\.?(wf-recorder|wl-screenrec)(-wrapped)?' >/dev/null 2>&1
}

stop_recording() {
  pkill -INT -u "$UID_NUM" -x '\.?(wf-recorder|wl-screenrec)(-wrapped)?' 2>/dev/null || true
  sleep 0.2
  cleanup_audio_modules
  local last_file=""
  [ -f "$STATE_FILE" ] && last_file="$(cat "$STATE_FILE" || true)"
  rm -f "$STATE_FILE"
  refresh_indicators
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u low -t 3500 -a "NixOS Capture" -i nix-snowflake \
      -h string:x-dunst-stack-tag:omarchy-record \
      "  Recording Stopped" "${last_file:-Saved in ~/Videos/Screencasts}" >/dev/null 2>&1 || true
  fi
}

if [ "${1:-}" = "--status" ] || [ "${1:-}" = "status" ]; then
  if is_recording; then
    jq -cn '{active: true, text: "󰻂", tooltip: "Screen Recording Active (click to stop)"}'
  else
    jq -cn '{active: false, text: "", tooltip: ""}'
  fi
  exit 0
fi

if [ "${1:-}" = "--stop" ] || [ "${1:-}" = "stop" ]; then
  if is_recording; then
    stop_recording
  fi
  exit 0
fi

if is_recording; then
  stop_recording
  exit 0
fi

FULLSCREEN=0
DESKTOP_AUDIO=0
MIC_AUDIO=0

while [ $# -gt 0 ]; do
  case "$1" in
    region) ;;
    full|fullscreen|--fullscreen|-f)
      FULLSCREEN=1
      ;;
    desktop-audio|--with-desktop-audio)
      DESKTOP_AUDIO=1
      ;;
    both-audio|--with-microphone-audio|--with-audio)
      DESKTOP_AUDIO=1
      MIC_AUDIO=1
      ;;
    *)
      echo "Usage: omarchy-screenrecord [region|fullscreen|desktop-audio|both-audio|--stop|--status]" >&2
      exit 1
      ;;
  esac
  shift
done

GEOM=""
if [ "$FULLSCREEN" -eq 0 ]; then
  GEOM="$(slurp 2>/dev/null)" || exit 0
  [ -n "$GEOM" ] || exit 0
fi

AUDIO_DEV=""
cleanup_audio_modules
if [ "$DESKTOP_AUDIO" -eq 1 ] && command -v pactl >/dev/null 2>&1; then
  def_sink="$(pactl get-default-sink 2>/dev/null || true)"
  def_src="$(pactl get-default-source 2>/dev/null || true)"
  if [ "$MIC_AUDIO" -eq 1 ] && [ -n "$def_sink" ] && [ -n "$def_src" ]; then
    m1="$(pactl load-module module-null-sink sink_name=omarchy_rec_mix sink_properties=device.description=OmarchyRecordMix 2>/dev/null || true)"
    m2="$(pactl load-module module-loopback source="${def_sink}.monitor" sink=omarchy_rec_mix latency_msec=20 2>/dev/null || true)"
    m3="$(pactl load-module module-loopback source="$def_src" sink=omarchy_rec_mix latency_msec=20 2>/dev/null || true)"
    printf '%s\n' "$m1" "$m2" "$m3" | awk 'NF > 0' > "$MODULES_FILE"
    AUDIO_DEV="omarchy_rec_mix.monitor"
  elif [ -n "$def_sink" ]; then
    AUDIO_DEV="${def_sink}.monitor"
  fi
fi

OUT="$DIR/Screencast-$(date +'%Y-%m-%d_%H-%M-%S').mp4"
printf '%s\n' "$OUT" > "$STATE_FILE"

if command -v wf-recorder >/dev/null 2>&1; then
  rec_args=(-f "$OUT")
  [ -n "$GEOM" ] && rec_args+=(-g "$GEOM")
  [ -n "$AUDIO_DEV" ] && rec_args+=("--audio=$AUDIO_DEV")
  nohup wf-recorder "${rec_args[@]}" >/dev/null 2>&1 &
elif command -v wl-screenrec >/dev/null 2>&1; then
  rec_args=(-f "$OUT")
  [ -n "$GEOM" ] && rec_args+=(-g "$GEOM")
  [ -n "$AUDIO_DEV" ] && rec_args+=(--audio --audio-device "$AUDIO_DEV")
  nohup wl-screenrec "${rec_args[@]}" >/dev/null 2>&1 &
else
  cleanup_audio_modules
  rm -f "$STATE_FILE"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -u critical -a "NixOS Capture" -i nix-snowflake \
      "  Screen Recorder Missing" "Install wf-recorder or wl-screenrec." >/dev/null 2>&1 || true
  fi
  exit 1
fi

sleep 0.15
refresh_indicators
omarchy-osd -i "recording" -m "Recording Started" 2>/dev/null || true
