export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-audio-switch — Cycle PipeWire / PulseAudio Output Sinks with OSD
# Uses pactl JSON when available, falling back cleanly to wpctl status parsing.
# ==============================================================================

cycle_via_pactl() {
  local default_sink sinks_json count next_name next_desc
  default_sink="$(pactl get-default-sink 2>/dev/null || true)"
  sinks_json="$(pactl -f json list sinks 2>/dev/null || echo '[]')"
  count="$(jq 'length' <<<"$sinks_json")"
  [ "$count" -gt 0 ] || return 1

  read -r next_name next_desc < <(
    jq -r --arg cur "$default_sink" '
      (to_entries | map(select(.value.name == $cur)) | .[0].key // -1) as $idx |
      .[(($idx + 1) % length)] |
      [.name, (.description // .properties."device.description" // .name)] | @tsv
    ' <<<"$sinks_json"
  )

  [ -n "$next_name" ] || return 1
  pactl set-default-sink "$next_name" >/dev/null 2>&1 || return 1
  omarchy-osd -i "volume-high" -m "${next_desc:-$next_name}"
  printf '%s\n' "${next_desc:-$next_name}"
  return 0
}

cycle_via_wpctl() {
  command -v wpctl >/dev/null 2>&1 || return 1
  local ids=() names=() active_idx=-1 idx=0
  local id active name

  while IFS=$'\t' read -r id active name; do
    [ -n "$id" ] || continue
    ids+=("$id")
    names+=("$name")
    [ "$active" = "1" ] && active_idx="$idx"
    idx=$((idx + 1))
  done < <(
    wpctl status 2>/dev/null | awk '
      /^Audio/ { in_audio=1; next }
      in_audio && /^[A-Z]/ { in_audio=0 }
      in_audio && /Sinks:/ { in_sinks=1; next }
      in_audio && in_sinks && /(Sources:|Filters:|Streams:|Settings)/ { in_sinks=0 }
      in_audio && in_sinks && match($0, /(\*?[[:space:]]*)([0-9]+)\.[[:space:]]+([^\[]+)/, m) {
        act = (index(m[1], "*") > 0) ? "1" : "0"
        nm = m[3]
        sub(/[[:space:]]+$/, "", nm)
        printf "%s\t%s\t%s\n", m[2], act, nm
      }
    '
  )

  local count="${#ids[@]}"
  [ "$count" -gt 0 ] || return 1
  local next_idx=$(( (active_idx + 1) % count ))
  wpctl set-default "${ids[$next_idx]}" >/dev/null 2>&1 || return 1
  omarchy-osd -i "volume-high" -m "${names[$next_idx]}"
  printf '%s\n' "${names[$next_idx]}"
  return 0
}

if command -v pactl >/dev/null 2>&1 && cycle_via_pactl; then
  exit 0
fi

if cycle_via_wpctl; then
  exit 0
fi

omarchy-osd -i "volume-muted" -m "No audio output sinks found"
exit 1
