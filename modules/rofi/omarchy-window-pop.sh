export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-window-pop — Upstream Super+O Window Pop-Out (Float + Center + Pin)
# Restores exact previous geometry or tiled state when invoked again.
# ==============================================================================

UID_NUM="$(id -u)"
STATE_DIR="${XDG_RUNTIME_DIR:-/run/user/$UID_NUM}/omarchy"
mkdir -p "$STATE_DIR"

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
  win_json="$(hyprctl activewindow -j 2>/dev/null || echo '{}')"
  addr="$(jq -r '.address // empty' <<<"$win_json")"
  [ -n "$addr" ] || exit 0

  pop_file="$STATE_DIR/pop-${addr}"
  is_pinned="$(jq -r '.pinned // false' <<<"$win_json")"
  has_tag="$(jq -r '(.tags // []) | index("pop") != null' <<<"$win_json")"

  if [ -f "$pop_file" ] || [ "$has_tag" = "true" ] || [ "$is_pinned" = "true" ]; then
    [ "$is_pinned" = "true" ] && hyprctl dispatch pin "address:$addr" >/dev/null 2>&1 || true
    hyprctl dispatch tagwindow -- "-pop" "address:$addr" >/dev/null 2>&1 || true

    if [ -f "$pop_file" ]; then
      was_float="$(jq -r '.floating // false' "$pop_file")"
      if [ "$was_float" = "true" ]; then
        ox="$(jq -r '.x // 100' "$pop_file")"
        oy="$(jq -r '.y // 100' "$pop_file")"
        ow="$(jq -r '.w // 900' "$pop_file")"
        oh="$(jq -r '.h // 600' "$pop_file")"
        hyprctl --batch "dispatch resizewindowpixel exact $ow $oh,address:$addr; dispatch movewindowpixel exact $ox $oy,address:$addr" >/dev/null 2>&1 || true
      else
        cur_float="$(jq -r '.floating // false' <<<"$win_json")"
        [ "$cur_float" = "true" ] && hyprctl dispatch togglefloating "address:$addr" >/dev/null 2>&1 || true
      fi
      rm -f "$pop_file"
    else
      cur_float="$(jq -r '.floating // false' <<<"$win_json")"
      [ "$cur_float" = "true" ] && hyprctl dispatch togglefloating "address:$addr" >/dev/null 2>&1 || true
    fi
    omarchy-osd -i "gaps" -m "Window: Docked"
    exit 0
  fi

  jq -cn \
    --argjson floating "$(jq '.floating // false' <<<"$win_json")" \
    --argjson x "$(jq '.at[0] // 100' <<<"$win_json")" \
    --argjson y "$(jq '.at[1] // 100' <<<"$win_json")" \
    --argjson w "$(jq '.size[0] // 900' <<<"$win_json")" \
    --argjson h "$(jq '.size[1] // 600' <<<"$win_json")" \
    '{floating: $floating, x: $x, y: $y, w: $w, h: $h}' > "$pop_file"

  cur_float="$(jq -r '.floating // false' <<<"$win_json")"
  [ "$cur_float" = "false" ] && hyprctl dispatch togglefloating "address:$addr" >/dev/null 2>&1 || true
  hyprctl --batch "dispatch resizewindowpixel exact 1100 720,address:$addr; dispatch centerwindow; dispatch pin address:$addr; dispatch tagwindow +pop address:$addr" >/dev/null 2>&1 || true
  omarchy-osd -i "gaps" -m "Window: Popped & Pinned"
  exit 0
fi

if pgrep -u "$UID_NUM" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
  mmsg dispatch togglefloating >/dev/null 2>&1 || true
  mmsg dispatch centerwin >/dev/null 2>&1 || true
fi
