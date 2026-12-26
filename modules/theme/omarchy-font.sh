export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-font — Monospace Font Switcher for NixOS (Fontconfig, Kitty, Foot, Bar)
# Usage: omarchy-font {current|list|set "<family>"|menu}
# ==============================================================================

FONTCONF="$HOME/.config/fontconfig/fonts.conf"
KITTY_CONF="$HOME/.config/kitty/kitty.conf"
FOOT_CONF="$HOME/.config/foot/foot.ini"
HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"

inplace_write() {
  local dest="$1"
  local dir tmp
  dir="$(dirname "$dest")"
  mkdir -p "$dir"
  tmp="$(mktemp "$dir/.font.tmp.XXXXXX")"
  cat > "$tmp"
  if [ -L "$dest" ]; then
    rm -f "$dest"
  fi
  if [ -f "$dest" ]; then
    chmod 0644 "$dest" 2>/dev/null || true
    cat "$tmp" > "$dest"
    rm -f "$tmp"
  else
    chmod 0644 "$tmp"
    mv -f "$tmp" "$dest"
  fi
}

get_current_font() {
  local cur=""
  if [ -f "$KITTY_CONF" ]; then
    cur="$(awk '/^font_family[[:space:]]+/ {sub(/^font_family[[:space:]]+/, ""); print; exit}' "$KITTY_CONF" || true)"
  fi
  if [ -z "$cur" ] && command -v fc-match >/dev/null 2>&1; then
    cur="$(fc-match monospace -f '%{family}\n' 2>/dev/null | cut -d',' -f1 || true)"
  fi
  printf '%s\n' "${cur:-JetBrainsMono Nerd Font}"
}

list_fonts() {
  if ! command -v fc-list >/dev/null 2>&1; then
    get_current_font
    return 0
  fi
  {
    fc-list :spacing=100 family 2>/dev/null || true
    fc-list :spacing=90 family 2>/dev/null || true
  } | tr ',' '\n' \
    | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' \
    | awk 'NF > 0 && $0 !~ /(Emoji|Symbols|omarchy|Nil|Cursor|Unifont|Braille|Dingbats|Math)/' \
    | sort -u
}

set_font() {
  local fam="${1:-}"
  if [ -z "$fam" ]; then
    echo "Usage: omarchy-font set \"<family>\"" >&2
    exit 1
  fi

  cat <<EOF | inplace_write "$FONTCONF"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <match target="pattern">
    <test qual="any" name="family"><string>monospace</string></test>
    <edit name="family" mode="prepend_first" binding="strong">
      <string>${fam}</string>
      <string>Symbols Nerd Font Mono</string>
      <string>Noto Color Emoji</string>
    </edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>sans-serif</string></test>
    <edit name="family" mode="prepend" binding="strong">
      <string>${fam}</string>
      <string>Symbols Nerd Font</string>
      <string>Noto Color Emoji</string>
    </edit>
  </match>
  <match target="pattern">
    <test qual="any" name="family"><string>serif</string></test>
    <edit name="family" mode="prepend" binding="strong">
      <string>${fam}</string>
      <string>Symbols Nerd Font</string>
      <string>Noto Color Emoji</string>
    </edit>
  </match>
</fontconfig>
EOF

  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f >/dev/null 2>&1 || true
  fi

  if [ -f "$KITTY_CONF" ]; then
    if grep -q '^font_family[[:space:]]\+' "$KITTY_CONF"; then
      sed "s|^font_family[[:space:]].*|font_family      ${fam}|" "$KITTY_CONF" | inplace_write "$KITTY_CONF"
    else
      { printf 'font_family      %s\n' "$fam"; cat "$KITTY_CONF"; } | inplace_write "$KITTY_CONF"
    fi
    pkill -USR1 -u "$(id -u)" -x '\.?kitty(-wrapped)?' 2>/dev/null || true
  fi

  if [ -f "$FOOT_CONF" ]; then
    if grep -q '^font=' "$FOOT_CONF"; then
      sed "s|^font=.*|font=${fam}:size=12, Symbols Nerd Font Mono:size=12|" "$FOOT_CONF" | inplace_write "$FOOT_CONF"
    fi
  fi

  if [ -f "$HOME/.config/rofi/config.rasi" ]; then
    sed "s|font:.*|font: \"${fam} 11\";|" "$HOME/.config/rofi/config.rasi" | inplace_write "$HOME/.config/rofi/config.rasi"
  fi

  if command -v quickshell-bar >/dev/null 2>&1 && quickshell-bar status >/dev/null 2>&1; then
    nohup quickshell-bar restart >/dev/null 2>&1 &
  fi

  omarchy-osd -i "font" -m "Font: ${fam}" 2>/dev/null || true
  printf '%s\n' "$fam"
}

menu_font() {
  local from_hub=0
  [ "${1:-}" = "--from-hub" ] && from_hub=1

  if ! command -v rofi >/dev/null 2>&1; then
    echo "omarchy-font: rofi is not installed" >&2
    exit 1
  fi
  if [ "$from_hub" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1 || true
    exit 0
  fi

  local cur chosen rc=0
  cur="$(get_current_font)"
  local entries=() f sel_idx=0 idx=0
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if [ "$f" = "$cur" ]; then
      entries+=("●  $f")
      sel_idx="$idx"
    else
      entries+=("   $f")
    fi
    idx=$((idx + 1))
  done < <(list_fonts)

  local args=(
    -dmenu -i -no-custom -p "  Font" -selected-row "$sel_idx"
    -kb-move-char-back "Control+b"
    -kb-move-char-forward "Control+f"
    -kb-accept-entry "Return,KP_Enter,Right"
    -kb-custom-1 "Left"
  )
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")

  chosen="$(printf '%s\n' "${entries[@]}" | rofi "${args[@]}")" || rc=$?
  if [ "$rc" -eq 10 ]; then
    [ "$from_hub" -eq 1 ] && exit 10
    exit 0
  elif [ "$rc" -ne 0 ]; then
    exit 0
  fi
  chosen="${chosen#●  }"
  chosen="${chosen#   }"
  [ -n "$chosen" ] && set_font "$chosen"
}

case "${1:-current}" in
  current) get_current_font ;;
  list)    list_fonts ;;
  set)     shift; set_font "${1:-}" ;;
  menu)    shift; menu_font "${1:-}" ;;
  *)
    echo "Usage: omarchy-font {current|list|set \"<family>\"|menu}" >&2
    exit 1
    ;;
esac
