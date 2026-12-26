export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-matugen — Dynamic Wallpaper -> Matugen Palette Pipeline
# Writes writable regular files IN-PLACE (preserving inode for FileView/inotify)
# to ~/.config/quickshell/colors.json, ~/.cache/theme/colors.json,
# ~/.config/current-theme/*, and ~/.config/omarchy/current/*.
# ==============================================================================

OMARCHY_DIR="${OMARCHY_CONFIG_DIR:-$HOME/.config/omarchy}"
CURRENT_DIR="$OMARCHY_DIR/current"
SHARED_CURRENT_DIR="$HOME/.config/current-theme"
QUICKSHELL_COLORS="$HOME/.config/quickshell/colors.json"
CACHE_THEME_COLORS="$HOME/.cache/theme/colors.json"
RAW_MATUGEN_JSON="$HOME/.cache/theme/matugen-raw.json"
STATE_DIR="$OMARCHY_DIR/state"
AUTO_STATE_FILE="$STATE_DIR/auto-matugen"
MODE_STATE_FILE="$STATE_DIR/matugen-mode"
MATUGEN_CONF="$HOME/.config/matugen/config.toml"

ensure_session_env() {
  local uid
  uid="$(id -u)"
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$uid}"
  if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
  fi
  if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/wayland-0" ]; then
    export WAYLAND_DISPLAY="wayland-0"
  fi
}

# Write in-place onto existing regular files so inotify / FileView inode watches
# trigger immediately, while unlinking any symlink first (never touching /nix/store).
inplace_write() {
  local dest="$1"
  local dir tmp
  dir="$(dirname "$dest")"
  mkdir -p "$dir"
  tmp="$(mktemp "$dir/.matugen.tmp.XXXXXX")"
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

inplace_copy() {
  local src="$1"
  local dest="$2"
  inplace_write "$dest" < "$src"
}

reload_quickshell_theme() {
  command -v quickshell >/dev/null 2>&1 || return 0
  quickshell ipc -p "$HOME/.config/quickshell" call theme reload >/dev/null 2>&1 || \
    quickshell ipc call theme reload >/dev/null 2>&1 || true
}

find_matugen_bin() {
  if command -v matugen >/dev/null 2>&1; then
    command -v matugen
    return 0
  fi
  local cand
  for cand in /nix/store/*matugen*/bin/matugen; do
    if [ -x "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done
  return 1
}

is_auto_enabled() {
  if [ -f "$AUTO_STATE_FILE" ]; then
    local val
    val="$(tr -d '[:space:]' < "$AUTO_STATE_FILE")"
    [ "$val" != "off" ] && [ "$val" != "0" ] && [ "$val" != "false" ]
    return $?
  fi
  return 0
}

get_saved_mode() {
  if [ -f "$MODE_STATE_FILE" ]; then
    local m
    m="$(tr -d '[:space:]' < "$MODE_STATE_FILE")"
    case "$m" in
      dark|light) printf '%s\n' "$m"; return 0 ;;
    esac
  fi
  printf '%s\n' "dark"
}

enrich_palette_json() {
  local json_file="$1"
  local wall_label="$2"
  jq --arg disp "Dynamic (${wall_label})" '
    def hex1(c): "0123456789abcdef" | index(c | ascii_downcase);
    def hex2(s): (hex1(s[0:1]) * 16 + hex1(s[1:2]));
    def hex_to_rgb(h):
      (h | ltrimstr("#")) as $s |
      [ hex2($s[0:2]), hex2($s[2:4]), hex2($s[4:6]) ];
    def to_hex2(n):
      (if n < 0 then 0 elif n > 255 then 255 else (n | round) end) as $v |
      (["0","1","2","3","4","5","6","7","8","9","a","b","c","d","e","f"]) as $d |
      ($d[($v / 16 | floor)] + $d[($v % 16)]);
    def rgb_to_hex(rgb):
      "#" + to_hex2(rgb[0]) + to_hex2(rgb[1]) + to_hex2(rgb[2]);
    def mix(h1; h2; t):
      hex_to_rgb(h1) as $a | hex_to_rgb(h2) as $b |
      rgb_to_hex([
        ($a[0] * (1 - t) + $b[0] * t),
        ($a[1] * (1 - t) + $b[1] * t),
        ($a[2] * (1 - t) + $b[2] * t)
      ]);

    def lum(h):
      hex_to_rgb(h) as $c |
      (0.2126 * $c[0] + 0.7152 * $c[1] + 0.0722 * $c[2]);

    .name = "matugen" |
    .display_name = $disp |
    .neovim_colorscheme = "matugen" |
    (if .variant == "light" then
      .bg          = mix(.bg; .accent; 0.06) |
      .bg_alt      = mix(.bg_alt; .accent; 0.10) |
      .surface     = mix(.surface; .accent; 0.14) |
      .surface_alt = mix(.surface_alt; .accent_alt; 0.20) |
      .border      = mix(.border; .accent; 0.24) |
      .overlay     = mix(.overlay; .accent; 0.32) |
      (if lum(.overlay) > (lum(.surface_alt) - 18) then
        .overlay = mix(.surface_alt; mix(.accent; "#000000"; 0.35); 0.34)
      else . end) |
      .fg          = mix(.fg; .accent; 0.12)
    else
      .bg_alt      = mix(.bg_alt; .accent; 0.08) |
      .bg          = mix(.bg; .accent; 0.12) |
      .surface     = mix(.surface; .accent; 0.18) |
      .surface_alt = mix(.surface_alt; .accent_alt; 0.24) |
      .border      = mix(.border; .accent; 0.26) |
      .overlay     = mix(.overlay; .accent; 0.38) |
      (if lum(.overlay) < (lum(.surface_alt) + 18) then
        .overlay = mix(.surface_alt; mix(.accent; "#ffffff"; 0.35); 0.34)
      else . end) |
      .fg          = mix(.fg; .accent; 0.16)
    end)
  ' "$json_file"
}

fallback_extract_json() {
  local img="$1"
  local mode="$2"
  local wall_label="$3"
  local magick_bin=""
  if command -v magick >/dev/null 2>&1; then
    magick_bin="magick"
  else
    local c
    for c in /nix/store/*imagemagick*/bin/magick; do
      if [ -x "$c" ]; then magick_bin="$c"; break; fi
    done
  fi
  local dom="#7aa2f7"
  if [ -n "$magick_bin" ]; then
    dom="$("$magick_bin" "$img" -resize 32x32\! -modulate 115,150,100 -colors 4 -unique-colors txt:- 2>/dev/null | grep -oE '#[0-9A-Fa-f]{6}' | tail -n 1 | tr '[:upper:]' '[:lower:]' || echo '#7aa2f7')"
    [ -n "$dom" ] || dom="#7aa2f7"
  fi
  local base_bg="#121318" base_fg="#e4e6ef" base_surf="#222530" base_surf_alt="#323748" base_ov="#565e78" base_mut="#686c7d" base_brd="#444a5e" tflav="mocha"
  if [ "$mode" = "light" ]; then
    base_bg="#f6f5f0"; base_fg="#1c1e26"; base_surf="#e8e7e0"; base_surf_alt="#dad8cf"; base_ov="#bcb9ad"; base_mut="#767882"; base_brd="#c5c4bc"; tflav="latte"
  fi
  jq -n \
    --arg disp "Dynamic (${wall_label})" \
    --arg var "$mode" \
    --arg tf "$tflav" \
    --arg bg "$base_bg" \
    --arg surf "$base_surf" \
    --arg surf_alt "$base_surf_alt" \
    --arg ov "$base_ov" \
    --arg fg "$base_fg" \
    --arg mut "$base_mut" \
    --arg brd "$base_brd" \
    --arg acc "$dom" \
    '{
      name: "matugen",
      display_name: $disp,
      variant: $var,
      neovim_colorscheme: "matugen",
      tmux_flavor: $tf,
      bg: $bg,
      bg_alt: $bg,
      surface: $surf,
      surface_alt: $surf_alt,
      overlay: $ov,
      fg: $fg,
      fg_dim: $fg,
      muted: $mut,
      border: $brd,
      accent: $acc,
      accent_alt: $acc,
      red: "#f7768e",
      green: "#9ece6a",
      yellow: "#e0af68",
      blue: $acc,
      magenta: "#bb9af7",
      cyan: "#7dcfff",
      orange: "#ff9e64",
      urgent: "#f7768e"
    }'
}

sync_templates_from_enriched_json() {
  local json="$1"

  jq -r '
    "# Generated by omarchy-matugen — Dynamic Wallpaper Palette",
    "OMARCHY_THEME_NAME=\"\(.name)\"",
    "OMARCHY_THEME_DISPLAY_NAME=\"\(.display_name)\"",
    "OMARCHY_THEME_VARIANT=\"\(.variant)\"",
    "OMARCHY_NEOVIM_COLORSCHEME=\"\(.neovim_colorscheme)\"",
    "OMARCHY_TMUX_FLAVOR=\"\(.tmux_flavor)\"",
    "OMARCHY_BG=\"\(.bg)\"",
    "OMARCHY_BG_ALT=\"\(.bg_alt)\"",
    "OMARCHY_SURFACE=\"\(.surface)\"",
    "OMARCHY_SURFACE_ALT=\"\(.surface_alt)\"",
    "OMARCHY_OVERLAY=\"\(.overlay)\"",
    "OMARCHY_FG=\"\(.fg)\"",
    "OMARCHY_FG_DIM=\"\(.fg_dim)\"",
    "OMARCHY_MUTED=\"\(.muted)\"",
    "OMARCHY_BORDER=\"\(.border)\"",
    "OMARCHY_ACCENT=\"\(.accent)\"",
    "OMARCHY_ACCENT_ALT=\"\(.accent_alt)\"",
    "OMARCHY_RED=\"\(.red)\"",
    "OMARCHY_GREEN=\"\(.green)\"",
    "OMARCHY_YELLOW=\"\(.yellow)\"",
    "OMARCHY_BLUE=\"\(.blue)\"",
    "OMARCHY_MAGENTA=\"\(.magenta)\"",
    "OMARCHY_CYAN=\"\(.cyan)\"",
    "OMARCHY_ORANGE=\"\(.orange)\"",
    "OMARCHY_URGENT=\"\(.urgent)\""
  ' "$json" | inplace_write "$CURRENT_DIR/colors.env"
  inplace_copy "$CURRENT_DIR/colors.env" "$SHARED_CURRENT_DIR/colors.env"


  jq -r '
    "* {\n" +
    "    bg:             \(.bg);\n" +
    "    bg-alt:         \(.bg_alt);\n" +
    "    surface:        \(.surface);\n" +
    "    surface-alt:    \(.surface_alt);\n" +
    "    overlay:        \(.overlay);\n" +
    "    fg:             \(.fg);\n" +
    "    fg-dim:         \(.fg_dim);\n" +
    "    fg-muted:       \(.muted);\n" +
    "    border-col:     \(.border);\n" +
    "    accent:         \(.accent);\n" +
    "    accent-hover:   \(.accent_alt);\n" +
    "    accent-alt:     \(.accent_alt);\n" +
    "    urgent:         \(.urgent);\n" +
    "    selected-fg:    \(.bg);\n" +
    "}"
  ' "$json" | inplace_write "$SHARED_CURRENT_DIR/rofi.rasi"
  inplace_copy "$SHARED_CURRENT_DIR/rofi.rasi" "$HOME/.config/rofi/omarchy-colors.rasi"

  jq -r '
    def h: ltrimstr("#");
    "general {\n    col.active_border = rgba(\(.accent|h)ee)\n    col.inactive_border = rgba(\(.border|h)aa)\n}"
  ' "$json" | inplace_write "$SHARED_CURRENT_DIR/hyprland.conf"

  jq -r '
    "@define-color background \(.bg);\n" +
    "@define-color bg-alt \(.bg_alt);\n" +
    "@define-color surface \(.surface);\n" +
    "@define-color surface-alt \(.surface_alt);\n" +
    "@define-color overlay \(.overlay);\n" +
    "@define-color foreground \(.fg);\n" +
    "@define-color fg-dim \(.fg_dim);\n" +
    "@define-color muted \(.muted);\n" +
    "@define-color border \(.border);\n" +
    "@define-color accent \(.accent);\n" +
    "@define-color accent-alt \(.accent_alt);\n" +
    "@define-color urgent \(.urgent);\n" +
    "@define-color red \(.red);\n" +
    "@define-color green \(.green);\n" +
    "@define-color yellow \(.yellow);\n" +
    "@define-color blue \(.blue);\n" +
    "@define-color magenta \(.magenta);\n" +
    "@define-color cyan \(.cyan);\n" +
    "@define-color orange \(.orange);"
  ' "$json" | inplace_write "$SHARED_CURRENT_DIR/waybar.css"

  jq -r '
    "## name: \(.display_name)\n## managed-by: omarchy-matugen\n" +
    "foreground \(.fg)\nbackground \(.bg)\n" +
    "selection_foreground \(.fg)\nselection_background \(.overlay)\n" +
    "cursor \(.accent)\ncursor_text_color \(.bg)\nurl_color \(.accent)\n" +
    "active_border_color \(.accent)\ninactive_border_color \(.border)\nbell_border_color \(.urgent)\n" +
    "active_tab_foreground \(.bg)\nactive_tab_background \(.accent)\n" +
    "inactive_tab_foreground \(.muted)\ninactive_tab_background \(.bg_alt)\ntab_bar_background \(.bg_alt)\n" +
    "color0 \(.surface)\ncolor1 \(.red)\ncolor2 \(.green)\ncolor3 \(.yellow)\n" +
    "color4 \(.blue)\ncolor5 \(.magenta)\ncolor6 \(.cyan)\ncolor7 \(.fg_dim)\n" +
    "color8 \(.muted)\ncolor9 \(.red)\ncolor10 \(.green)\ncolor11 \(.yellow)\n" +
    "color12 \(.blue)\ncolor13 \(.magenta)\ncolor14 \(.cyan)\ncolor15 \(.fg)"
  ' "$json" | inplace_write "$SHARED_CURRENT_DIR/kitty.conf"

  jq -r '
    def h: ltrimstr("#");
    "[colors-dark]\nalpha=1.0\n" +
    "background=\(.bg|h)\nforeground=\(.fg|h)\n" +
    "selection-foreground=\(.fg|h)\nselection-background=\(.overlay|h)\n" +
    "urls=\(.accent|h)\ncursor=\(.bg|h) \(.accent|h)\n" +
    "search-box-no-match=\(.bg|h) \(.red|h)\nsearch-box-match=\(.bg|h) \(.yellow|h)\n" +
    "regular0=\(.surface|h)\nregular1=\(.red|h)\nregular2=\(.green|h)\nregular3=\(.yellow|h)\n" +
    "regular4=\(.blue|h)\nregular5=\(.magenta|h)\nregular6=\(.cyan|h)\nregular7=\(.fg_dim|h)\n" +
    "bright0=\(.muted|h)\nbright1=\(.red|h)\nbright2=\(.green|h)\nbright3=\(.yellow|h)\n" +
    "bright4=\(.blue|h)\nbright5=\(.magenta|h)\nbright6=\(.cyan|h)\nbright7=\(.fg|h)"
  ' "$json" | inplace_write "$HOME/.config/foot/current-theme.ini"

  jq -r '
    "[global]\n    frame_color = \"\(.border)\"\n    separator_color = frame\n    highlight = \"\(.accent)\"\n\n" +
    "[urgency_low]\n    background = \"\(.bg)\"\n    foreground = \"\(.fg_dim)\"\n    frame_color = \"\(.border)\"\n    highlight = \"\(.accent)\"\n    timeout = 4\n\n" +
    "[urgency_normal]\n    background = \"\(.bg)\"\n    foreground = \"\(.fg)\"\n    frame_color = \"\(.accent)\"\n    highlight = \"\(.accent)\"\n    timeout = 6\n\n" +
    "[urgency_critical]\n    background = \"\(.surface)\"\n    foreground = \"\(.fg)\"\n    frame_color = \"\(.urgent)\"\n    highlight = \"\(.urgent)\"\n    timeout = 0"
  ' "$json" | inplace_write "$HOME/.config/dunst/dunstrc.d/99-omarchy-theme.conf"

  jq -r '
    def h: ltrimstr("#");
    "root_color=0x\(.bg|h)ff\nfocus_color=0x\(.accent|h)ff\nborder_color=0x\(.border|h)ff\n" +
    "urgent_color=0x\(.urgent|h)ff\nmaximized_screen_color=0x\(.accent|h)ff\n" +
    "scratchpad_color=0x\(.accent_alt|h)ff\nglobal_color=0x\(.magenta|h)ff\noverlay_color=0x\(.cyan|h)ff"
  ' "$json" | inplace_write "$HOME/.config/mango/omarchy-colors.conf"

  jq -r '
    "theme[main_bg]=\"\(.bg)\"\ntheme[main_fg]=\"\(.fg)\"\ntheme[title]=\"\(.fg)\"\n" +
    "theme[hi_fg]=\"\(.accent)\"\ntheme[selected_bg]=\"\(.surface_alt)\"\ntheme[selected_fg]=\"\(.accent)\"\n" +
    "theme[inactive_fg]=\"\(.muted)\"\ntheme[graph_text]=\"\(.fg_dim)\"\ntheme[meter_bg]=\"\(.surface)\"\ntheme[proc_misc]=\"\(.cyan)\"\n" +
    "theme[cpu_box]=\"\(.border)\"\ntheme[mem_box]=\"\(.border)\"\ntheme[net_box]=\"\(.border)\"\ntheme[proc_box]=\"\(.border)\"\ntheme[div_line]=\"\(.border)\"\n" +
    "theme[temp_start]=\"\(.green)\"\ntheme[temp_mid]=\"\(.yellow)\"\ntheme[temp_end]=\"\(.red)\"\n" +
    "theme[cpu_start]=\"\(.cyan)\"\ntheme[cpu_mid]=\"\(.accent)\"\ntheme[cpu_end]=\"\(.magenta)\"\n" +
    "theme[free_start]=\"\(.green)\"\ntheme[free_mid]=\"\(.cyan)\"\ntheme[free_end]=\"\(.blue)\"\n" +
    "theme[cached_start]=\"\(.blue)\"\ntheme[cached_mid]=\"\(.accent_alt)\"\ntheme[cached_end]=\"\(.magenta)\"\n" +
    "theme[available_start]=\"\(.yellow)\"\ntheme[available_mid]=\"\(.orange)\"\ntheme[available_end]=\"\(.red)\"\n" +
    "theme[used_start]=\"\(.green)\"\ntheme[used_mid]=\"\(.yellow)\"\ntheme[used_end]=\"\(.red)\"\n" +
    "theme[download_start]=\"\(.green)\"\ntheme[download_mid]=\"\(.cyan)\"\ntheme[download_end]=\"\(.accent)\"\n" +
    "theme[upload_start]=\"\(.accent_alt)\"\ntheme[upload_mid]=\"\(.orange)\"\ntheme[upload_end]=\"\(.red)\"\n" +
    "theme[process_start]=\"\(.green)\"\ntheme[process_mid]=\"\(.accent)\"\ntheme[process_end]=\"\(.red)\""
  ' "$json" | inplace_write "$HOME/.config/btop/themes/omarchy.theme"
  inplace_copy "$HOME/.config/btop/themes/omarchy.theme" "$HOME/.config/btop/themes/current.theme"
}

update_kitty_live() {
  local kitty_dir="$HOME/.config/kitty"
  local theme_conf="$kitty_dir/current-theme.conf"
  [ -d "$kitty_dir" ] && [ -f "$theme_conf" ] || return 0

  ln -sfn "current-theme.conf" "$kitty_dir/dark-theme.auto.conf"
  ln -sfn "current-theme.conf" "$kitty_dir/light-theme.auto.conf"
  ln -sfn "current-theme.conf" "$kitty_dir/no-preference-theme.auto.conf"

  local rc_cmd=""
  if command -v kitten >/dev/null 2>&1; then
    rc_cmd="kitten"
  elif command -v kitty >/dev/null 2>&1; then
    rc_cmd="kitty"
  fi
  if [ -n "$rc_cmd" ]; then
    local sock
    for sock in /tmp/kitty* "$XDG_RUNTIME_DIR"/kitty*; do
      [ -S "$sock" ] || continue
      "$rc_cmd" @ --to "unix:$sock" set-colors --all --configured "$theme_conf" >/dev/null 2>&1 || true
    done
  fi

  pkill -USR1 -u "$(id -u)" -x '\.?kitty(-wrapped)?' 2>/dev/null || true

  local osc_payload
  osc_payload="$(awk '
    /^foreground[[:space:]]+/           { printf "\033]10;%s\033\\", $2 }
    /^background[[:space:]]+/           { printf "\033]11;%s\033\\", $2 }
    /^cursor[[:space:]]+/               { printf "\033]12;%s\033\\", $2 }
    /^selection_background[[:space:]]+/ { printf "\033]17;%s\033\\", $2 }
    /^selection_foreground[[:space:]]+/ { printf "\033]19;%s\033\\", $2 }
    /^color([0-9]|1[0-5])[[:space:]]+/  {
      idx = substr($1, 6)
      printf "\033]4;%s;%s\033\\", idx, $2
    }
  ' "$theme_conf")"

  if [ -n "$osc_payload" ]; then
    local seen_pts=" "
    local kpid cpid fd pts
    for kpid in $(pgrep -u "$(id -u)" -x '\.?kitty(-wrapped)?' 2>/dev/null || true); do
      for cpid in $(cat "/proc/$kpid/task/"*/children 2>/dev/null || true); do
        for fd in 0 1 2; do
          pts="$(readlink -f "/proc/$cpid/fd/$fd" 2>/dev/null || true)"
          case "$pts" in
            /dev/pts/[0-9]*)
              if [ -w "$pts" ] && [[ "$seen_pts" != *" $pts "* ]]; then
                seen_pts="$seen_pts$pts "
                printf '%s' "$osc_payload" > "$pts" 2>/dev/null || true
              fi
              ;;
          esac
        done
      done
    done
  fi
}

apply_gtk_color_scheme() {
  local variant="$1"
  command -v gsettings >/dev/null 2>&1 || return 0
  [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || return 0

  local schema_dir="${GSETTINGS_SCHEMA_DIR:-}"
  if [ -z "$schema_dir" ]; then
    local cand
    for cand in /nix/store/*gsettings-desktop-schemas*/share/gsettings-schemas/*/glib-2.0/schemas; do
      if [ -f "$cand/gschemas.compiled" ]; then
        schema_dir="$cand"
        break
      fi
    done
  fi

  local scheme="prefer-dark"
  local gtk_theme="Adwaita-dark"
  if [ "$variant" = "light" ]; then
    scheme="prefer-light"
    gtk_theme="Adwaita"
  fi

  if [ -n "$schema_dir" ]; then
    GSETTINGS_SCHEMA_DIR="$schema_dir" gsettings set org.gnome.desktop.interface color-scheme "$scheme" >/dev/null 2>&1 || true
    GSETTINGS_SCHEMA_DIR="$schema_dir" gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme" >/dev/null 2>&1 || true
  else
    gsettings set org.gnome.desktop.interface color-scheme "$scheme" >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme" >/dev/null 2>&1 || true
  fi
}

update_hyprlock_colors() {
  local lock_conf="$HOME/.config/hypr/hyprlock.conf"
  [ -f "$lock_conf" ] || return 0
  local bg_hex="${1#\#}" fg_hex="${2#\#}" acc_hex="${3#\#}"
  local br bg_g bb fr fg_g fb ar ag ab
  br=$((16#${bg_hex:0:2})); bg_g=$((16#${bg_hex:2:2})); bb=$((16#${bg_hex:4:2}))
  fr=$((16#${fg_hex:0:2})); fg_g=$((16#${fg_hex:2:2})); fb=$((16#${fg_hex:4:2}))
  ar=$((16#${acc_hex:0:2})); ag=$((16#${acc_hex:2:2})); ab=$((16#${acc_hex:4:2}))

  sed -E \
    -e "s|^([[:space:]]*outer_color[[:space:]]*=).*|\1 rgba($ar, $ag, $ab, 1.0)|" \
    -e "s|^([[:space:]]*inner_color[[:space:]]*=).*|\1 rgba($br, $bg_g, $bb, 0.88)|" \
    -e "s|^([[:space:]]*font_color[[:space:]]*=).*|\1 rgba($fr, $fg_g, $fb, 1.0)|" \
    "$lock_conf" | inplace_write "$lock_conf"
}

update_niri_colors() {
  local niri_conf="$HOME/.config/niri/config.kdl"
  local accent="$1" border="$2" urgent="$3"
  [ -f "$niri_conf" ] || return 0
  if grep -q '// BEGIN_OMARCHY_NIRI_RING' "$niri_conf"; then
    awk -v acc="$accent" -v brd="$border" -v urg="$urgent" '
      /\/\/ BEGIN_OMARCHY_NIRI_RING/ {
        print; print "        active-color \"" acc "\""; print "        inactive-color \"" brd "\""; in_ring = 1; next
      }
      /\/\/ END_OMARCHY_NIRI_RING/ { in_ring = 0; print; next }
      /\/\/ BEGIN_OMARCHY_NIRI_BORDER/ {
        print; print "        active-color \"" acc "\""; print "        inactive-color \"" brd "\""; print "        urgent-color \"" urg "\""; in_brd = 1; next
      }
      /\/\/ END_OMARCHY_NIRI_BORDER/ { in_brd = 0; print; next }
      !in_ring && !in_brd { print }
    ' "$niri_conf" | inplace_write "$niri_conf"
  fi
}

auto_only=0
apply_raw_only=0
notify=1
mode=""
scheme_type="scheme-fidelity"
wallpaper=""

while [ $# -gt 0 ]; do
  case "$1" in
    --auto) auto_only=1 ;;
    --apply-raw) apply_raw_only=1 ;;
    -q|--quiet|--no-notify) notify=0 ;;
    -m|--mode)
      shift
      mode="${1:-dark}"
      mkdir -p "$STATE_DIR"
      printf '%s\n' "$mode" > "$MODE_STATE_FILE"
      ;;
    -t|--type)
      shift
      scheme_type="${1:-scheme-fidelity}"
      ;;
    --status)
      if is_auto_enabled; then echo "on"; else echo "off"; fi
      exit 0
      ;;
    --enable)
      mkdir -p "$STATE_DIR"
      printf 'on\n' > "$AUTO_STATE_FILE"
      exit 0
      ;;
    --disable)
      mkdir -p "$STATE_DIR"
      printf 'off\n' > "$AUTO_STATE_FILE"
      exit 0
      ;;
    --toggle-auto)
      ensure_session_env
      mkdir -p "$STATE_DIR"
      if is_auto_enabled; then
        printf 'off\n' > "$AUTO_STATE_FILE"
        notify-send -u low -t 2200 -i nix-snowflake "  Dynamic Wallpaper Theme" "Disabled automatic palette extraction on wallpaper change" >/dev/null 2>&1 || true
        echo "off"
        exit 0
      else
        printf 'on\n' > "$AUTO_STATE_FILE"
        notify-send -u low -t 2200 -i nix-snowflake "  Dynamic Wallpaper Theme" "Enabled automatic palette extraction on wallpaper change" >/dev/null 2>&1 || true
      fi
      ;;
    -h|--help|help)
      cat <<'EOF'
Usage: omarchy-matugen [options] [<wallpaper-path>]

Options:
  <wallpaper-path>     Extract palette from image (defaults to current wallpaper)
  --auto               Run only if dynamic auto-theme mode is enabled
  --apply-raw          Post-hook mode: apply ~/.cache/theme/matugen-raw.json
  --mode <dark|light>  Color scheme mode (persisted)
  --type <scheme>      Matugen scheme (scheme-fidelity, scheme-vibrant, etc.)
  --toggle-auto        Toggle automatic theme generation on wallpaper change
  --status             Print dynamic auto-theme state (on/off)
  --no-notify          Suppress desktop notification
EOF
      exit 0
      ;;
    *)
      wallpaper="$1"
      ;;
  esac
  shift
done

if [ "$auto_only" -eq 1 ]; then
  if ! is_auto_enabled; then
    exit 0
  fi
elif [ "$apply_raw_only" -eq 0 ]; then
  mkdir -p "$STATE_DIR"
  printf 'on\n' > "$AUTO_STATE_FILE"
fi

[ -n "$mode" ] || mode="$(get_saved_mode)"

if [ -z "$wallpaper" ]; then
  if [ -f "$HOME/.cache/current-wallpaper" ]; then
    wallpaper="$(head -n 1 "$HOME/.cache/current-wallpaper" || true)"
  elif command -v omarchy-wallpaper >/dev/null 2>&1; then
    wallpaper="$(omarchy-wallpaper current || true)"
  fi
fi

ensure_session_env

mkdir -p \
  "$HOME/.config/quickshell" \
  "$HOME/.cache/theme" \
  "$SHARED_CURRENT_DIR" \
  "$CURRENT_DIR" \
  "$HOME/.config/foot" \
  "$HOME/.config/mango" \
  "$HOME/.config/dunst/dunstrc.d" \
  "$HOME/.config/btop/themes" \
  "$HOME/.config/rofi" \
  "$HOME/.config/kitty"

wall_label="wallpaper"
if [ -n "$wallpaper" ]; then
  wall_label="$(basename "$wallpaper")"
  wall_label="${wall_label%.*}"
fi

raw_tmp="$(mktemp "$HOME/.cache/theme/.matugen-raw.XXXXXX")"
if [ "$apply_raw_only" -eq 1 ] && [ -s "$RAW_MATUGEN_JSON" ]; then
  cp "$RAW_MATUGEN_JSON" "$raw_tmp"
else
  if [ -z "$wallpaper" ] || [ ! -f "$wallpaper" ]; then
    rm -f "$raw_tmp"
    echo "omarchy-matugen: wallpaper not found: ${wallpaper:-<empty>}" >&2
    exit 1
  fi
  MATUGEN_BIN="$(find_matugen_bin || true)"
  if [ -n "$MATUGEN_BIN" ] && [ -f "$MATUGEN_CONF" ] && \
     OMARCHY_MATUGEN_HOOK=1 "$MATUGEN_BIN" -c "$MATUGEN_CONF" image "$wallpaper" --source-color-index 0 -m "$mode" -t "$scheme_type" -q >/dev/null 2>&1 && \
     [ -s "$RAW_MATUGEN_JSON" ]; then
    cp "$RAW_MATUGEN_JSON" "$raw_tmp"
  else
    fallback_extract_json "$wallpaper" "$mode" "$wall_label" > "$raw_tmp"
  fi
fi

# 1. Enrich surfaces/fg & write IN-PLACE to all writable colors.json targets
enrich_palette_json "$raw_tmp" "$wall_label" | inplace_write "$CURRENT_DIR/colors.json"
rm -f "$raw_tmp"
inplace_copy "$CURRENT_DIR/colors.json" "$QUICKSHELL_COLORS"
inplace_copy "$CURRENT_DIR/colors.json" "$CACHE_THEME_COLORS"
inplace_copy "$CURRENT_DIR/colors.json" "$SHARED_CURRENT_DIR/colors.json"
printf 'matugen\n' | inplace_write "$CURRENT_DIR/theme.name"
printf 'matugen\n' | inplace_write "$SHARED_CURRENT_DIR/name"

# 2. Sync all desktop templates from enriched palette & notify Quickshell
sync_templates_from_enriched_json "$CURRENT_DIR/colors.json"
reload_quickshell_theme

variant="$(jq -r '.variant' "$CURRENT_DIR/colors.json")"
bg="$(jq -r '.bg' "$CURRENT_DIR/colors.json")"
fg="$(jq -r '.fg' "$CURRENT_DIR/colors.json")"
accent="$(jq -r '.accent' "$CURRENT_DIR/colors.json")"
border="$(jq -r '.border' "$CURRENT_DIR/colors.json")"
urgent="$(jq -r '.urgent' "$CURRENT_DIR/colors.json")"

# 3. Apply GTK scheme first, then live-recolor Kitty (sockets + PTY OSC + auto.conf)
apply_gtk_color_scheme "$variant"
if [ -f "$SHARED_CURRENT_DIR/kitty.conf" ]; then
  inplace_copy "$SHARED_CURRENT_DIR/kitty.conf" "$HOME/.config/kitty/current-theme.conf"
  update_kitty_live
fi

# 4. Reload Waybar, Btop & Dunst
pkill -USR2 -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true
pkill -USR2 -u "$(id -u)" -x '\.?btop(-wrapped)?' 2>/dev/null || true
if pgrep -u "$(id -u)" -x '\.?dunst(-wrapped)?' >/dev/null 2>&1 && command -v dunstctl >/dev/null 2>&1; then
  dunstctl reload >/dev/null 2>&1 || true
fi

# 5. Reload MangoWC, Hyprland, Hyprlock & Niri borders
if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1 && command -v mmsg >/dev/null 2>&1; then
  mmsg dispatch reload_config >/dev/null 2>&1 || true
fi

if [ -d "$HOME/.config/hypr" ]; then
  printf 'return {\n    active_border = "rgba(%sff)",\n    inactive_border = "rgba(%sff)",\n}\n' "${accent#\#}" "${border#\#}" \
    | inplace_write "$HOME/.config/hypr/omarchy-colors.lua"
  update_hyprlock_colors "$bg" "$fg" "$accent"
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    hyprctl reload >/dev/null 2>&1 || true
  fi
fi

update_niri_colors "$accent" "$border" "$urgent"

if [ "$notify" -eq 1 ] && command -v notify-send >/dev/null 2>&1; then
  if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ] && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    notify-send -u low -t 2200 -a "NixOS Dynamic Theme" ${wallpaper:+-i "$wallpaper"} \
      -h string:x-dunst-stack-tag:omarchy-theme \
      "  Dynamic Wallpaper Theme" "Synced palette from ${wall_label} (${accent})" >/dev/null 2>&1 || true
  fi
fi

printf 'matugen\n'
