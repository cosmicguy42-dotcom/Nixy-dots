OMARCHY_DIR="${OMARCHY_CONFIG_DIR:-$HOME/.config/omarchy}"
PALETTES_FILE="$OMARCHY_DIR/palettes.json"
CUR_DIR="$HOME/.config/current-theme"
QS_COLORS="$HOME/.config/quickshell/colors.json"
RAW_MATUGEN="$HOME/.cache/theme/matugen-raw.json"
STATE_DIR="$OMARCHY_DIR/state"
AUTO_FILE="$STATE_DIR/auto-matugen"
MODE_FILE="$STATE_DIR/matugen-mode"
MATUGEN_CONF="$HOME/.config/matugen/config.toml"
ICON_THEME_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/icon-theme"
ICON_VARIANT_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/icon-variant"
CANONICAL_ORDER=(
  tokyo-night catppuccin catppuccin-latte rose-pine rose-pine-moon gruvbox everforest nord kanagawa
  matte-black osaka-jade ristretto flexoki-light afterglow anduril-bluechip ethereal
  hackerman jade-horse last-horizon lumon lupine miasma solitude starship vantablack white
  chaos-theory blueberry-dark
)
ensure_env() {
  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
  [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ] && export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus" || true
  if [ -z "${WAYLAND_DISPLAY:-}" ]; then
    local ws
    for ws in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
      [[ "${ws##*/}" =~ ^wayland-[0-9]+$ ]] && [ -S "$ws" ] && { export WAYLAND_DISPLAY="${ws##*/}"; break; }
    done
  fi
  if [ -z "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && [ -d "$XDG_RUNTIME_DIR/hypr" ]; then
    local hs hpid
    for hs in "$XDG_RUNTIME_DIR/hypr"/*; do
      [ -S "$hs/.socket.sock" ] || continue
      hpid="$(head -n 1 "$hs/hyprland.lock" 2>/dev/null || true)"
      if [ -n "$hpid" ] && kill -0 "$hpid" 2>/dev/null; then
        export HYPRLAND_INSTANCE_SIGNATURE="${hs##*/}"
        break
      fi
    done
  fi
  if [ -z "${MANGO_INSTANCE_SIGNATURE:-}" ]; then
    local ms mpid
    for ms in "$XDG_RUNTIME_DIR"/mango-[0-9]*.sock; do
      [ -S "$ms" ] || continue
      mpid="${ms##*/mango-}"; mpid="${mpid%.sock}"
      if [[ "$mpid" =~ ^[0-9]+$ ]] && kill -0 "$mpid" 2>/dev/null; then
        export MANGO_INSTANCE_SIGNATURE="$ms"
        break
      fi
    done
  fi
}
inplace_write() { local dest="$1" dir tmp
  dir="$(dirname "$dest")"; mkdir -p "$dir"; tmp="$(mktemp "$dir/.om.XXXXXX")"
  cat > "$tmp"; [ -L "$dest" ] && rm -f "$dest"
  if [ -f "$dest" ]; then chmod 0644 "$dest" 2>/dev/null || true; cat "$tmp" > "$dest"; rm -f "$tmp"
  else chmod 0644 "$tmp"; mv -f "$tmp" "$dest"; fi; }
symlink_safe_write() { local dest="$1" real_dest dir tmp
  real_dest="$dest"
  if [ -L "$dest" ]; then real_dest="$(realpath "$dest" 2>/dev/null || printf '%s' "$dest")"; fi
  dir="$(dirname "$real_dest")"; mkdir -p "$dir"; tmp="$(mktemp "$dir/.oms.XXXXXX")"
  cat > "$tmp"
  if [ -f "$real_dest" ]; then chmod 0644 "$real_dest" 2>/dev/null || true; cat "$tmp" > "$real_dest"; rm -f "$tmp"
  else chmod 0644 "$tmp"; mv -f "$tmp" "$real_dest"; fi; }
get_active_icon_theme() {
  local raw=""
  [ -f "$ICON_THEME_FILE" ] && raw="$(tr -d '[:space:]' < "$ICON_THEME_FILE" || true)"
  [ -z "$raw" ] && [ -f "$ICON_VARIANT_FILE" ] && raw="$(tr -d '[:space:]' < "$ICON_VARIANT_FILE" || true)"
  case "$raw" in
    dark|Maxy-Mono-Dark) printf 'Maxy-Mono-Dark\n' ;;
    blue|Maxy-Mono-Blue|"") printf 'Maxy-Mono-Blue\n' ;;
    *) printf '%s\n' "$raw" ;;
  esac
}
sync_gtk_portal_theme() {
  local variant="$1" icon_theme="$2" sc="prefer-dark" gt="Adwaita-dark" prefer_dark="1" ics="dark"
  local sd="${GSETTINGS_SCHEMA_DIR:-}" dconf_bin="" gs_bin="" c gdir gini
  if [ "$variant" = "light" ]; then
    sc="prefer-light"
    gt="Adwaita"
    prefer_dark="0"
    ics="light"
  fi
  for gdir in "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-3.0" "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-4.0"; do
    gini="$gdir/settings.ini"
    local is_gtk4=0
    [[ "$gdir" == */gtk-4.0 ]] && is_gtk4=1
    if [ -e "$gini" ]; then
      awk -v gt="$gt" -v pd="$prefer_dark" -v it="$icon_theme" -v ics="$ics" -v g4="$is_gtk4" '
        BEGIN { s=0; ft=0; fp=0; fi=0; fc=0 }
        /^\[Settings\]/ { s=1; print; next }
        /^gtk-theme-name=/ { print "gtk-theme-name=" gt; ft=1; next }
        /^gtk-interface-color-scheme=/ { if (g4 == 1) { print "gtk-interface-color-scheme=" ics; fc=1 } next }
        /^gtk-application-prefer-dark-theme=/ { print "gtk-application-prefer-dark-theme=" pd; fp=1; next }
        /^gtk-icon-theme-name=/ { print "gtk-icon-theme-name=" it; fi=1; next }
        { print }
        END {
          if (!s) print "[Settings]"
          if (!fp) print "gtk-application-prefer-dark-theme=" pd
          if (!fi) print "gtk-icon-theme-name=" it
          if (g4 == 1 && !fc) print "gtk-interface-color-scheme=" ics
          if (!ft) print "gtk-theme-name=" gt
        }
      ' "$gini" | inplace_write "$gini"
    fi
  done
  [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ] || return 0
  if command -v dconf >/dev/null 2>&1; then
    dconf_bin="$(command -v dconf)"
  else
    for c in "/etc/profiles/per-user/$(id -un)/bin/dconf" /run/current-system/sw/bin/dconf /nix/store/*-dconf-*/bin/dconf; do
      [ -x "$c" ] && { dconf_bin="$c"; break; }
    done
  fi
  if [ -n "$dconf_bin" ]; then
    "$dconf_bin" write /org/gnome/desktop/interface/color-scheme "'$sc'" >/dev/null 2>&1 || true
    "$dconf_bin" write /org/gnome/desktop/interface/gtk-theme "'$gt'" >/dev/null 2>&1 || true
    "$dconf_bin" write /org/gnome/desktop/interface/icon-theme "'$icon_theme'" >/dev/null 2>&1 || true
  fi
  if command -v gsettings >/dev/null 2>&1; then
    gs_bin="$(command -v gsettings)"
  elif [ -x /run/current-system/sw/bin/gsettings ]; then
    gs_bin="/run/current-system/sw/bin/gsettings"
  fi
  if [ -n "$gs_bin" ]; then
    if [ -z "$sd" ] || [ ! -f "$sd/gschemas.compiled" ]; then
      for c in \
        /run/current-system/sw/share/gsettings-schemas/*/glib-2.0/schemas \
        "/etc/profiles/per-user/$(id -un)/share/gsettings-schemas"/*/glib-2.0/schemas \
        /nix/store/*gsettings-desktop-schemas*/share/gsettings-schemas/*/glib-2.0/schemas; do
        [ -f "$c/gschemas.compiled" ] && { sd="$c"; break; }
      done
    fi
    if [ -n "$sd" ] && [ -f "$sd/gschemas.compiled" ]; then
      GSETTINGS_SCHEMA_DIR="$sd" "$gs_bin" set org.gnome.desktop.interface color-scheme "$sc" >/dev/null 2>&1 || true
      GSETTINGS_SCHEMA_DIR="$sd" "$gs_bin" set org.gnome.desktop.interface gtk-theme "$gt" >/dev/null 2>&1 || true
      GSETTINGS_SCHEMA_DIR="$sd" "$gs_bin" set org.gnome.desktop.interface icon-theme "$icon_theme" >/dev/null 2>&1 || true
    fi
  fi
}
get_cur_slug() { local cur=""; [ -f "$CUR_DIR/name" ] && cur="$(tr -d '[:space:]' < "$CUR_DIR/name")"
  if [[ "$cur" == @(matugen|dynamic) ]] && [ -f "$CUR_DIR/colors.json" ]; then printf 'matugen\n'; return 0; fi
  if [ -n "$cur" ] && jq -e --arg s "$cur" 'has($s)' "$PALETTES_FILE" >/dev/null 2>&1; then printf '%s\n' "$cur"; else printf 'tokyo-night\n'; fi; }
resolve_slug() { local q="$1" qn; qn="$(printf '%s' "$q" | tr '[:upper:]' '[:lower:]' | sed 's/é/e/g; s/[[:space:]_]\+/-/g')"
  jq -r --arg q "$q" --arg qn "$qn" '
    if has($q) then $q elif has($qn) then $qn
    else (to_entries[] | select((.value.display_name | ascii_downcase | gsub("é";"e") | gsub("[ _]+";"-")) == $qn) | .key) // empty end
  ' "$PALETTES_FILE" | head -n 1; }
reload_kitty_live() {
  local kdir="$HOME/.config/kitty" tconf="$HOME/.config/kitty/current-theme.conf" rc="" sock osc seen=" " kp cp fd pts
  [ -f "$tconf" ] || return 0
  rm -f "$kdir"/*-theme.auto.conf 2>/dev/null || true
  if command -v kitten >/dev/null 2>&1; then rc="kitten"; elif command -v kitty >/dev/null 2>&1; then rc="kitty"; fi
  if [ -n "$rc" ]; then
    for sock in /tmp/kitty* "$XDG_RUNTIME_DIR"/kitty*; do
      if [ -S "$sock" ]; then
        "$rc" @ --to "unix:$sock" set-colors --all --configured "$tconf" >/dev/null 2>&1 || true
        "$rc" @ --to "unix:$sock" set-background-opacity --all 0.84 >/dev/null 2>&1 || true
      fi
    done
  fi
  pkill -USR1 -u "$(id -u)" -x '\.?kitty(-wrapped)?' 2>/dev/null || true
  osc="$(awk '
    /^foreground[[:space:]]+/           { printf "\033]10;%s\033\\", $2 }
    /^background[[:space:]]+/           { printf "\033]11;%s\033\\", $2 }
    /^cursor[[:space:]]+/               { printf "\033]12;%s\033\\", $2 }
    /^selection_background[[:space:]]+/ { printf "\033]17;%s\033\\", $2 }
    /^selection_foreground[[:space:]]+/ { printf "\033]19;%s\033\\", $2 }
    /^color([0-9]|1[0-5])[[:space:]]+/  { printf "\033]4;%s;%s\033\\", substr($1,6), $2 }
  ' "$tconf")"
  [ -n "$osc" ] || return 0
  for kp in $(pgrep -u "$(id -u)" -x '\.?kitty(-wrapped)?' 2>/dev/null || true); do
    for cp in $(cat "/proc/$kp/task/"*/children 2>/dev/null || true); do
      for fd in 0 1 2; do
        pts="$(readlink -f "/proc/$cp/fd/$fd" 2>/dev/null || true)"
        if [[ "$pts" == /dev/pts/[0-9]* ]] && [ -w "$pts" ] && [[ "$seen" != *" $pts "* ]]; then
          seen="$seen$pts "; printf '%s' "$osc" > "$pts" 2>/dev/null || true; fi; done; done; done; }
render_and_reload() { local slug="$1" notify="$2" note_title="$3" note_body="$4" note_icon="${5:-nix-snowflake}"
  ensure_env
  mkdir -p "$CUR_DIR" "$OMARCHY_DIR" "$HOME/.cache/theme"
  [ ! -e "$OMARCHY_DIR/current" ] && ln -sfn "../current-theme" "$OMARCHY_DIR/current"
  inplace_write "$CUR_DIR/colors.json"
  inplace_write "$QS_COLORS" < "$CUR_DIR/colors.json"
  [ ! -L "$HOME/.cache/theme/colors.json" ] && ln -sfn "../../.config/current-theme/colors.json" "$HOME/.cache/theme/colors.json"
  printf '%s\n' "$slug" | inplace_write "$CUR_DIR/name"
  printf '%s\n' "$slug" | inplace_write "$CUR_DIR/theme.name"
  local name="" disp="" var="" nvim="" tfl="" bg="" bga="" srf="" srfa="" ov="" fg="" fgd="" mut="" brd="" acc="" acca="" urg="" rd="" gr="" yl="" bl="" mg="" cy="" or=""
  eval "$(jq -r '@sh "name=\(.name) disp=\(.display_name) var=\(.variant) nvim=\(.neovim_colorscheme) tfl=\(.tmux_flavor) bg=\(.bg) bga=\(.bg_alt) srf=\(.surface) srfa=\(.surface_alt) ov=\(.overlay) fg=\(.fg) fgd=\(.fg_dim) mut=\(.muted) brd=\(.border) acc=\(.accent) acca=\(.accent_alt) urg=\(.urgent) rd=\(.red) gr=\(.green) yl=\(.yellow) bl=\(.blue) mg=\(.magenta) cy=\(.cyan) or=\(.orange)"' "$CUR_DIR/colors.json")"
  local bh="${bg#\#}" sh_hex="${srf#\#}" fh="${fg#\#}" ah="${acc#\#}" aah="${acca#\#}" uh="${urg#\#}" mh="${mg#\#}" ch="${cy#\#}" icon_theme
  bh="${bh:0:6}"; sh_hex="${sh_hex:0:6}"; fh="${fh:0:6}"; ah="${ah:0:6}"; aah="${aah:0:6}"; uh="${uh:0:6}"; mh="${mh:0:6}"; ch="${ch:0:6}"
  icon_theme="$(get_active_icon_theme)"
  printf '# Generated by omarchy-theme (%s)\nOMARCHY_THEME_NAME="%s"\nOMARCHY_THEME_DISPLAY_NAME="%s"\nOMARCHY_THEME_VARIANT="%s"\nOMARCHY_NEOVIM_COLORSCHEME="%s"\nOMARCHY_TMUX_FLAVOR="%s"\nOMARCHY_BG="%s"\nOMARCHY_BG_ALT="%s"\nOMARCHY_SURFACE="%s"\nOMARCHY_SURFACE_ALT="%s"\nOMARCHY_OVERLAY="%s"\nOMARCHY_FG="%s"\nOMARCHY_FG_DIM="%s"\nOMARCHY_MUTED="%s"\nOMARCHY_BORDER="%s"\nOMARCHY_ACCENT="%s"\nOMARCHY_ACCENT_ALT="%s"\nOMARCHY_URGENT="%s"\nOMARCHY_RED="%s"\nOMARCHY_GREEN="%s"\nOMARCHY_YELLOW="%s"\nOMARCHY_BLUE="%s"\nOMARCHY_MAGENTA="%s"\nOMARCHY_CYAN="%s"\nOMARCHY_ORANGE="%s"\n' "$disp" "$name" "$disp" "$var" "$nvim" "$tfl" "$bg" "$bga" "$srf" "$srfa" "$ov" "$fg" "$fgd" "$mut" "$brd" "$acc" "$acca" "$urg" "$rd" "$gr" "$yl" "$bl" "$mg" "$cy" "$or" | inplace_write "$CUR_DIR/colors.env"
  printf '@define-color background %s;\n@define-color foreground %s;\n@define-color bg %s;\n@define-color bg-alt %s;\n@define-color surface %s;\n@define-color surface-alt %s;\n@define-color overlay %s;\n@define-color fg %s;\n@define-color fg-dim %s;\n@define-color muted %s;\n@define-color border %s;\n@define-color accent %s;\n@define-color accent-alt %s;\n@define-color red %s;\n@define-color green %s;\n@define-color yellow %s;\n@define-color blue %s;\n@define-color magenta %s;\n@define-color cyan %s;\n@define-color orange %s;\n@define-color urgent %s;\n' "$bg" "$fg" "$bg" "$bga" "$srf" "$srfa" "$ov" "$fg" "$fgd" "$mut" "$brd" "$acc" "$acca" "$rd" "$gr" "$yl" "$bl" "$mg" "$cy" "$or" "$urg" | inplace_write "$CUR_DIR/waybar.css"
  printf 'configuration {\n    show-icons: true;\n    icon-theme: "%s";\n}\n* {\n    bg: #%sbf; bg-alt: #ffffff10; surface: #%sd9; surface-alt: %s; overlay: %s;\n    fg: %s; fg-dim: %s; fg-muted: %s; border-col: #ffffff2b;\n    accent: %s; accent-hover: %s; accent-alt: %s; urgent: %s; selected-fg: %s;\n}\n' "$icon_theme" "$bh" "$sh_hex" "$srfa" "$ov" "$fg" "$fgd" "$mut" "$acc" "$acca" "$acca" "$urg" "$bg" | inplace_write "$CUR_DIR/rofi.rasi"
  inplace_write "$HOME/.config/rofi/omarchy-colors.rasi" < "$CUR_DIR/rofi.rasi"
  printf 'general {\n    col.active_border = rgba(ffffff2b) rgba(%s24) 45deg\n    col.inactive_border = rgba(ffffff12)\n}\n' "$ah" | inplace_write "$CUR_DIR/hyprland.conf"
  local acc_rgba urg_rgba fg_rgba bg_rgba
  acc_rgba="rgba($((16#${ah:0:2})), $((16#${ah:2:2})), $((16#${ah:4:2})), 0.95)"
  urg_rgba="rgba($((16#${uh:0:2})), $((16#${uh:2:2})), $((16#${uh:4:2})), 0.95)"
  fg_rgba="rgba($((16#${fh:0:2})), $((16#${fh:2:2})), $((16#${fh:4:2})), 1.0)"
  bg_rgba="rgba($((16#${bh:0:2})), $((16#${bh:2:2})), $((16#${bh:4:2})), 0.82)"
  printf '\044omarchy_accent = %s\n\044omarchy_urgent = %s\n\044omarchy_fg = %s\n\044omarchy_bg = %s\n' "$acc_rgba" "$urg_rgba" "$fg_rgba" "$bg_rgba" | inplace_write "$CUR_DIR/hyprlock-colors.conf"
  printf '## name: %s\nbackground_opacity 0.84\ndynamic_background_opacity yes\nforeground %s\nbackground %s\nselection_foreground %s\nselection_background %s\ncursor %s\ncursor_text_color %s\nurl_color %s\nactive_border_color %s\ninactive_border_color %s\nbell_border_color %s\nactive_tab_foreground %s\nactive_tab_background %s\ninactive_tab_foreground %s\ninactive_tab_background %s\ntab_bar_background %s\ncolor0 %s\ncolor1 %s\ncolor2 %s\ncolor3 %s\ncolor4 %s\ncolor5 %s\ncolor6 %s\ncolor7 %s\ncolor8 %s\ncolor9 %s\ncolor10 %s\ncolor11 %s\ncolor12 %s\ncolor13 %s\ncolor14 %s\ncolor15 %s\n' "$disp" "$fg" "$bg" "$fg" "$ov" "$acc" "$bg" "$acc" "$acc" "$brd" "$urg" "$bg" "$acc" "$mut" "$bga" "$bga" "$srf" "$rd" "$gr" "$yl" "$bl" "$mg" "$cy" "$fgd" "$mut" "$rd" "$gr" "$yl" "$bl" "$mg" "$cy" "$fg" | inplace_write "$CUR_DIR/kitty.conf"
  inplace_write "$HOME/.config/kitty/current-theme.conf" < "$CUR_DIR/kitty.conf"
  printf '[colors-dark]\nalpha=0.84\nbackground=%s\nforeground=%s\nselection-foreground=%s\nselection-background=%s\nurls=%s\ncursor=%s %s\nsearch-box-no-match=%s %s\nsearch-box-match=%s %s\nregular0=%s\nregular1=%s\nregular2=%s\nregular3=%s\nregular4=%s\nregular5=%s\nregular6=%s\nregular7=%s\nbright0=%s\nbright1=%s\nbright2=%s\nbright3=%s\nbright4=%s\nbright5=%s\nbright6=%s\nbright7=%s\n' "${bg#\#}" "${fg#\#}" "${fg#\#}" "${ov#\#}" "${acc#\#}" "${bg#\#}" "${acc#\#}" "${bg#\#}" "${rd#\#}" "${bg#\#}" "${yl#\#}" "${srf#\#}" "${rd#\#}" "${gr#\#}" "${yl#\#}" "${bl#\#}" "${mg#\#}" "${cy#\#}" "${fgd#\#}" "${mut#\#}" "${rd#\#}" "${gr#\#}" "${yl#\#}" "${bl#\#}" "${mg#\#}" "${cy#\#}" "${fg#\#}" | inplace_write "$HOME/.config/foot/current-theme.ini"
  inplace_write "$HOME/.config/foot/omarchy-colors.ini" < "$HOME/.config/foot/current-theme.ini"
  printf 'theme[main_bg]="%s"\ntheme[main_fg]="%s"\ntheme[title]="%s"\ntheme[hi_fg]="%s"\ntheme[selected_bg]="%s"\ntheme[selected_fg]="%s"\ntheme[inactive_fg]="%s"\ntheme[graph_text]="%s"\ntheme[meter_bg]="%s"\ntheme[proc_misc]="%s"\ntheme[cpu_box]="%s"\ntheme[mem_box]="%s"\ntheme[net_box]="%s"\ntheme[proc_box]="%s"\ntheme[div_line]="%s"\ntheme[temp_start]="%s"\ntheme[temp_mid]="%s"\ntheme[temp_end]="%s"\ntheme[cpu_start]="%s"\ntheme[cpu_mid]="%s"\ntheme[cpu_end]="%s"\ntheme[free_start]="%s"\ntheme[free_mid]="%s"\ntheme[free_end]="%s"\ntheme[cached_start]="%s"\ntheme[cached_mid]="%s"\ntheme[cached_end]="%s"\ntheme[available_start]="%s"\ntheme[available_mid]="%s"\ntheme[available_end]="%s"\ntheme[used_start]="%s"\ntheme[used_mid]="%s"\ntheme[used_end]="%s"\ntheme[download_start]="%s"\ntheme[download_mid]="%s"\ntheme[download_end]="%s"\ntheme[upload_start]="%s"\ntheme[upload_mid]="%s"\ntheme[upload_end]="%s"\ntheme[process_start]="%s"\ntheme[process_mid]="%s"\ntheme[process_end]="%s"\n' "$bg" "$fg" "$fg" "$acc" "$srfa" "$acc" "$mut" "$fgd" "$srf" "$cy" "$brd" "$brd" "$brd" "$brd" "$brd" "$gr" "$yl" "$rd" "$cy" "$acc" "$mg" "$gr" "$cy" "$bl" "$bl" "$acca" "$mg" "$yl" "$or" "$rd" "$gr" "$yl" "$rd" "$gr" "$cy" "$acc" "$acca" "$or" "$rd" "$gr" "$acc" "$rd" | inplace_write "$HOME/.config/btop/themes/omarchy.theme"
  inplace_write "$HOME/.config/btop/themes/current.theme" < "$HOME/.config/btop/themes/omarchy.theme"
  printf '[global]\n    frame_color = "#ffffff2b"\n    separator_color = "#ffffff18"\n    highlight = "%s"\n[urgency_low]\n    background = "#%sbf"\n    foreground = "%s"\n    frame_color = "#ffffff2b"\n    highlight = "%s"\n    timeout = 4\n[urgency_normal]\n    background = "#%sbf"\n    foreground = "%s"\n    frame_color = "#ffffff2b"\n    highlight = "%s"\n    timeout = 6\n[urgency_critical]\n    background = "#%sd9"\n    foreground = "%s"\n    frame_color = "#%s88"\n    highlight = "%s"\n    timeout = 0\n' "$acc" "$bh" "$fgd" "$acc" "$bh" "$fg" "$acc" "$sh_hex" "$fg" "$uh" "$urg" | inplace_write "$HOME/.config/dunst/dunstrc.d/99-omarchy-theme.conf"
  printf 'root_color=0x%sff\nfocus_color=0xffffff2b\nborder_color=0xffffff12\nurgent_color=0x%sff\nmaximized_screen_color=0x%s55\nscratchpad_color=0x%s88\nglobal_color=0x%s88\noverlay_color=0x%s88\n' "$bh" "$uh" "$ah" "$aah" "$mh" "$ch" | inplace_write "$HOME/.config/mango/omarchy-colors.conf"
  command -v quickshell >/dev/null 2>&1 && quickshell ipc -p "$HOME/.config/quickshell" call theme reload >/dev/null 2>&1 || true
  sync_gtk_portal_theme "$var" "$icon_theme"
  reload_kitty_live
  pkill -USR2 -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true
  pkill -USR2 -u "$(id -u)" -x '\.?btop(-wrapped)?' 2>/dev/null || true
  pgrep -u "$(id -u)" -x '\.?dunst(-wrapped)?' >/dev/null 2>&1 && dunstctl reload >/dev/null 2>&1 || true
  if [ -n "${MANGO_INSTANCE_SIGNATURE:-}" ] || pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
    mmsg dispatch reload_config >/dev/null 2>&1 || true
  fi
  if [ -d "$HOME/.config/hypr" ]; then
    printf 'return {\n    active_border = { colors = { "rgba(ffffff2b)", "rgba(%s24)" }, angle = 45 },\n    inactive_border = "rgba(ffffff12)",\n}\n' "$ah" | inplace_write "$HOME/.config/hypr/omarchy-colors.lua"
    if [ -f "$HOME/.config/hypr/hyprlock.conf" ] && grep -q '^# BEGIN OMARCHY THEME' "$HOME/.config/hypr/hyprlock.conf"; then
      awk -v a="$acc_rgba" -v u="$urg_rgba" -v f="$fg_rgba" -v b="$bg_rgba" '
        /^# BEGIN OMARCHY THEME/ {
          print
          print "$omarchy_accent = " a
          print "$omarchy_urgent = " u
          print "$omarchy_fg = " f
          print "$omarchy_bg = " b
          in_blk = 1
          next
        }
        /^# END OMARCHY THEME/ { in_blk = 0; print; next }
        !in_blk { print }
      ' "$HOME/.config/hypr/hyprlock.conf" | symlink_safe_write "$HOME/.config/hypr/hyprlock.conf"
    fi
    [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && { hyprctl reload config-only >/dev/null 2>&1 || hyprctl reload >/dev/null 2>&1 || true; }; fi
  if [ -f "$HOME/.config/niri/config.kdl" ] && grep -q '// BEGIN_OMARCHY_NIRI_RING' "$HOME/.config/niri/config.kdl"; then
    awk -v u="$urg" '
      /\/\/ BEGIN_OMARCHY_NIRI_RING/ { print; print "        active-color \"#ffffff2b\"\n        inactive-color \"#ffffff12\""; r=1; next }
      /\/\/ END_OMARCHY_NIRI_RING/ { r=0; print; next }
      /\/\/ BEGIN_OMARCHY_NIRI_BORDER/ { print; print "        active-color \"#ffffff2b\"\n        inactive-color \"#ffffff12\"\n        urgent-color \"" u "\""; d=1; next }
      /\/\/ END_OMARCHY_NIRI_BORDER/ { d=0; print; next }
      !r && !d { print }
    ' "$HOME/.config/niri/config.kdl" | symlink_safe_write "$HOME/.config/niri/config.kdl"; fi
  if [ "$notify" -eq 1 ] && command -v notify-send >/dev/null 2>&1 && [ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    notify-send -u low -t 2200 -a "$note_title" -i "$note_icon" -h string:x-dunst-stack-tag:omarchy-theme "  $note_title" "$note_body" >/dev/null 2>&1 || true; fi; }
cmd_matugen() { local auto_only=0 apply_raw=0 notify=1 mode="" stype="scheme-fidelity" wall=""
  mkdir -p "$STATE_DIR"
  while [ $# -gt 0 ]; do
    case "$1" in
      --auto) auto_only=1 ;; --apply-raw) apply_raw=1 ;; -q|--quiet|--no-notify) notify=0 ;;
      -m|--mode) shift; mode="${1:-dark}"; printf '%s\n' "$mode" > "$MODE_FILE" ;;
      -t|--type) shift; stype="${1:-scheme-fidelity}" ;;
      --status) if [ ! -f "$AUTO_FILE" ] || [[ "$(tr -d '[:space:]' < "$AUTO_FILE")" != @(off|0|false) ]]; then echo "on"; else echo "off"; fi; exit 0 ;;
      --enable) printf 'on\n' > "$AUTO_FILE"; exit 0 ;; --disable) printf 'off\n' > "$AUTO_FILE"; exit 0 ;;
      --toggle-auto)
        if [ ! -f "$AUTO_FILE" ] || [[ "$(tr -d '[:space:]' < "$AUTO_FILE")" != @(off|0|false) ]]; then
          printf 'off\n' > "$AUTO_FILE"; omarchy-osd -i "info" -m "Auto-Theme: Off" 2>/dev/null || true; echo "off"; exit 0; fi
        printf 'on\n' > "$AUTO_FILE"; omarchy-osd -i "info" -m "Auto-Theme: On" 2>/dev/null || true ;;
      *) wall="$1" ;;
    esac; shift; done
  if [ "$auto_only" -eq 1 ] && [ -f "$AUTO_FILE" ] && [[ "$(tr -d '[:space:]' < "$AUTO_FILE")" == @(off|0|false) ]]; then exit 0; fi
  [ "$auto_only" -eq 0 ] && [ "$apply_raw" -eq 0 ] && printf 'on\n' > "$AUTO_FILE"
  if [ -z "$mode" ]; then if [ -f "$MODE_FILE" ]; then mode="$(tr -d '[:space:]' < "$MODE_FILE")"; else mode="dark"; fi; fi
  if [ -z "$wall" ] && [ -f "$HOME/.cache/current-wallpaper" ]; then wall="$(head -n 1 "$HOME/.cache/current-wallpaper" || true)"; fi
  local label="wallpaper" mbin="" raw_tmp
  [ -n "$wall" ] && { label="$(basename "$wall")"; label="${label%.*}"; }
  raw_tmp="$(mktemp "$HOME/.cache/theme/.raw.XXXXXX")"
  if [ "$apply_raw" -eq 1 ] && [ -s "$RAW_MATUGEN" ]; then cp "$RAW_MATUGEN" "$raw_tmp"
  else
    [ -n "$wall" ] && [ -f "$wall" ] || { rm -f "$raw_tmp"; echo "omarchy-matugen: wallpaper not found: ${wall:-<empty>}" >&2; exit 1; }
    if command -v matugen >/dev/null 2>&1; then mbin="$(command -v matugen)"; fi
    if [ -n "$mbin" ] && [ -f "$MATUGEN_CONF" ] && OMARCHY_MATUGEN_HOOK=1 "$mbin" -c "$MATUGEN_CONF" image "$wall" --source-color-index 0 -m "$mode" -t "$stype" -q >/dev/null 2>&1 && [ -s "$RAW_MATUGEN" ]; then
      cp "$RAW_MATUGEN" "$raw_tmp"
    else
      jq -n --arg m "$mode" '{name:"matugen",display_name:"Matugen",variant:$m,neovim_colorscheme:"matugen",tmux_flavor:(if $m=="light" then "latte" else "mocha" end),bg:(if $m=="light" then "#f6f5f0" else "#121318" end),bg_alt:"#121318",surface:"#222530",surface_alt:"#323748",overlay:"#565e78",fg:(if $m=="light" then "#1c1e26" else "#e4e6ef" end),fg_dim:"#c6c6ce",muted:"#686c7d",border:"#444a5e",accent:"#7dc4e4",accent_alt:"#bb9af7",red:"#f7768e",green:"#9ece6a",yellow:"#e0af68",blue:"#7dc4e4",magenta:"#bb9af7",cyan:"#7dcfff",orange:"#ff9e64",urgent:"#f7768e"}' > "$raw_tmp"
    fi; fi
  local enriched acc
  enriched="$(jq --arg disp "Dynamic (${label})" '
    def h1(c): "0123456789abcdef" | index(c | ascii_downcase);
    def rgb(h): (h | ltrimstr("#")) as $s | [ h1($s[0:1])*16+h1($s[1:2]), h1($s[2:3])*16+h1($s[3:4]), h1($s[4:5])*16+h1($s[5:6]) ];
    def hx(n): (if n<0 then 0 elif n>255 then 255 else (n|round) end) as $v | "0123456789abcdef" as $d | ($d[($v/16|floor):($v/16|floor)+1] + $d[($v%16):($v%16)+1]);
    def mix(a; b; t): rgb(a) as $x | rgb(b) as $y | ("#" + hx($x[0]*(1-t)+$y[0]*t) + hx($x[1]*(1-t)+$y[1]*t) + hx($x[2]*(1-t)+$y[2]*t));
    def lum(h): rgb(h) as $c | (0.2126*$c[0] + 0.7152*$c[1] + 0.0722*$c[2]);
    .name = "matugen" | .display_name = $disp | .neovim_colorscheme = "matugen" |
    (if .variant == "light" then
      .bg = mix(.bg;.accent;0.06) | .bg_alt = mix(.bg_alt;.accent;0.10) | .surface = mix(.surface;.accent;0.14) |
      .surface_alt = mix(.surface_alt;.accent_alt;0.20) | .border = mix(.border;.accent;0.24) | .overlay = mix(.overlay;.accent;0.32) |
      (if lum(.overlay) > (lum(.surface_alt) - 18) then .overlay = mix(.surface_alt; mix(.accent;"#000000";0.35); 0.34) else . end) | .fg = mix(.fg;.accent;0.12)
    else
      .bg_alt = mix(.bg_alt;.accent;0.08) | .bg = mix(.bg;.accent;0.12) | .surface = mix(.surface;.accent;0.18) |
      .surface_alt = mix(.surface_alt;.accent_alt;0.24) | .border = mix(.border;.accent;0.26) | .overlay = mix(.overlay;.accent;0.38) |
      (if lum(.overlay) < (lum(.surface_alt) + 18) then .overlay = mix(.surface_alt; mix(.accent;"#ffffff";0.35); 0.34) else . end) | .fg = mix(.fg;.accent;0.16)
    end)
  ' "$raw_tmp")"
  rm -f "$raw_tmp"
  acc="$(jq -r '.accent' <<<"$enriched")"
  printf '%s\n' "$enriched" | render_and_reload "matugen" "$notify" "Dynamic Theme" "Synced palette from ${label} (${acc})" "${wall:-nix-snowflake}"
  printf 'matugen\n'; }
cmd_set() { local notify=1 target=""
  while [ $# -gt 0 ]; do case "$1" in -q|--quiet|--no-notify) notify=0 ;; --no-wallpaper) ;; *) target="$1" ;; esac; shift; done
  [ -n "$target" ] || { echo "Usage: omarchy-theme set [--no-notify] <slug>" >&2; exit 1; }
  if [[ "$target" == @(matugen|dynamic|auto) ]]; then local ma=(); [ "$notify" -eq 0 ] && ma+=(--no-notify); cmd_matugen "${ma[@]}"; return 0; fi
  mkdir -p "$STATE_DIR"; printf 'off\n' > "$AUTO_FILE"
  local slug disp var; slug="$(resolve_slug "$target")"
  [ -n "$slug" ] || { echo "omarchy-theme: unknown theme '$target'" >&2; exit 1; }
  read -r disp var < <(jq -r --arg s "$slug" '.[$s] | [.display_name, .variant] | @tsv' "$PALETTES_FILE")
  jq --arg s "$slug" '.[$s]' "$PALETTES_FILE" | render_and_reload "$slug" "$notify" "Maxy Theme" "Applied ${disp} (${var})"
  printf '%s\n' "$slug"; }
cmd_menu() { local from_hub=0 backend="auto" cur cur_idx=0 idx=1 s disp var mark vtag chosen="" rc=0 itheme
  while [ $# -gt 0 ]; do
    case "$1" in --from-hub) from_hub=1 ;; --rofi) backend="rofi" ;; --island) backend="island" ;; esac; shift
  done
  ensure_env
  if [[ "$backend" == @(auto|island) ]] && [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ] && command -v quickshell-bar >/dev/null 2>&1; then
    exec quickshell-bar compact theme
  fi
  if [ "$from_hub" -eq 0 ] && pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
    pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true; exit 0; fi
  cur="$(get_cur_slug)"
  itheme="$(get_active_icon_theme)"
  local slugs=("dynamic") entries=()
  if [[ "$cur" == @(dynamic|matugen) ]]; then entries+=("$(printf '󰄬  %-24s  󰸉' "Dynamic Wallpaper")"); else entries+=("$(printf '󰄰  %-24s  󰸉' "Dynamic Wallpaper")"); fi
  while IFS=$'\t' read -r s disp var; do
    slugs+=("$s")
    if [ "$s" = "$cur" ]; then mark="󰄬"; cur_idx="$idx"; else mark="󰄰"; fi
    if [ "$var" = "light" ]; then vtag="󰖨"; else vtag="󰖔"; fi
    entries+=("$(printf '%s  %-24s  %s' "$mark" "$disp" "$vtag")"); idx=$((idx + 1))
  done < <(jq -r --argjson ord "$(printf '%s\n' "${CANONICAL_ORDER[@]}" | jq -R . | jq -s .)" '$ord[] as $k | .[$k] | [.name, .display_name, .variant] | @tsv' "$PALETTES_FILE")
  local rasi="$HOME/.config/rofi/omarchy-theme.rasi"
  local args=(-dmenu -i -no-custom -no-show-icons -icon-theme "$itheme" -format "i" -selected-row "$cur_idx" -a "$cur_idx" -p "  Theme"
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" -kb-accept-entry "Return,KP_Enter,Right" -kb-custom-1 "Left")
  [ -f "$rasi" ] && args+=(-theme "$rasi")
  chosen="$(printf '%s\n' "${entries[@]}" | rofi "${args[@]}")" || rc=$?
  [ "$rc" -eq 10 ] && { [ "$from_hub" -eq 1 ] && exit 10; exit 0; }
  [ "$rc" -ne 0 ] && exit 0
  [[ "$chosen" =~ ^[0-9]+$ ]] && [ "$chosen" -lt "${#slugs[@]}" ] && cmd_set "${slugs[$chosen]}"
}
case "${1:-}" in
  matugen) shift; cmd_matugen "$@" ;;
  set)     shift; cmd_set "$@" ;;
  menu)    shift; cmd_menu "$@" ;;
  next|prev)
    cur="$(get_cur_slug)"; dir=1; [ "$1" = "prev" ] && dir=-1; idx=0
    for i in "${!CANONICAL_ORDER[@]}"; do [ "${CANONICAL_ORDER[$i]}" = "$cur" ] && { idx="$i"; break; }; done
    cmd_set "${CANONICAL_ORDER[$(( (idx + dir + ${#CANONICAL_ORDER[@]}) % ${#CANONICAL_ORDER[@]} ))]}" ;;
  current)
    cur="$(get_cur_slug)"
    case "${2:-}" in
      --json) if [ -f "$CUR_DIR/colors.json" ]; then cat "$CUR_DIR/colors.json"; else jq --arg s "$cur" '.[$s]' "$PALETTES_FILE"; fi ;;
      --name|--display-name) if [ -f "$CUR_DIR/colors.json" ]; then jq -r '.display_name' "$CUR_DIR/colors.json"; else jq -r --arg s "$cur" '.[$s].display_name' "$PALETTES_FILE"; fi ;;
      *) printf '%s\n' "$cur" ;;
    esac ;;
  list)
    cur="$(get_cur_slug)"
    case "${2:-}" in
      --json) jq --arg c "$cur" '[to_entries[].value | . + {active: (.name == $c)}]' "$PALETTES_FILE" ;;
      -v|--verbose|--pretty)
        printf '%s %-18s  %-18s  (%-5s)  nvim:%s\n' "$(if [[ "$cur" == @(matugen|dynamic) ]]; then echo '*'; else echo ' '; fi)" "dynamic" "Dynamic Wallpaper" "auto" "matugen"
        for s in "${CANONICAL_ORDER[@]}"; do jq -r --arg s "$s" --arg c "$cur" '.[$s] | "\((if .name==$c then "*" else " " end)) \(.name | . + (" " * (18 - length)))  \(.display_name | . + (" " * (18 - length)))  (\(.variant))  nvim:\(.neovim_colorscheme)"' "$PALETTES_FILE"; done ;;
      *) printf 'dynamic\n'; printf '%s\n' "${CANONICAL_ORDER[@]}" ;;
    esac ;;
  *) echo "Usage: omarchy-theme {list|current|set <slug>|next|prev|menu|matugen ...}" >&2; exit 1 ;;
esac
