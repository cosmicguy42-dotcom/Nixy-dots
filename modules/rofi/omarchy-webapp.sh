export PATH="$HOME/.local/bin:$PATH"
# ==============================================================================
# omarchy-webapp — Chromeless WebApp Launcher, Installer & Remover
# Usage: omarchy-webapp {launch <url>|install [name url [icon]]|remove|list}
# ==============================================================================

APPS_DIR="$HOME/.local/share/applications"
ICONS_DIR="$HOME/.local/share/icons/omarchy-webapps"
HUB_RASI="$HOME/.config/rofi/omarchy-hub.rasi"
mkdir -p "$APPS_DIR" "$ICONS_DIR"

rofi_prompt() {
  local prompt="$1"
  local placeholder="${2:-}"
  local args=(-dmenu -p "$prompt" -theme-str 'listview { lines: 0; }')
  [ -f "$HUB_RASI" ] && args=(-theme "$HUB_RASI" "${args[@]}")
  [ -n "$placeholder" ] && args+=(-theme-str "entry { placeholder: \"${placeholder}\"; }")
  rofi "${args[@]}" </dev/null
}

find_app_browser() {
  local b
  for b in helium chromium brave google-chrome-stable vivaldi; do
    if command -v "$b" >/dev/null 2>&1; then
      printf '%s\n' "$b"
      return 0
    fi
  done
  return 1
}

launch_url() {
  local url="${1:-}"
  if [ -z "$url" ]; then
    echo "Usage: omarchy-webapp launch <url>" >&2
    exit 1
  fi
  local browser=""
  if browser="$(find_app_browser)"; then
    nohup "$browser" --app="$url" >/dev/null 2>&1 &
  elif command -v librewolf >/dev/null 2>&1; then
    nohup librewolf --new-window "$url" >/dev/null 2>&1 &
  elif command -v xdg-open >/dev/null 2>&1; then
    nohup xdg-open "$url" >/dev/null 2>&1 &
  else
    echo "omarchy-webapp: no browser found" >&2
    exit 1
  fi
}

slugify() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'
}

install_webapp() {
  local name="${1:-}"
  local url="${2:-}"
  local icon_src="${3:-}"

  if [ -z "$name" ]; then
    name="$(rofi_prompt "  App Name" "e.g. GitHub")" || exit 0
  fi
  [ -n "$name" ] || exit 0

  if [ -z "$url" ]; then
    url="$(rofi_prompt "  App URL" "https://...")" || exit 0
  fi
  [ -n "$url" ] || exit 0
  case "$url" in
    http://*|https://*) ;;
    *) url="https://$url" ;;
  esac

  local slug
  slug="$(slugify "$name")"
  [ -n "$slug" ] || slug="webapp"

  local icon_val="web-browser"
  local icon_dest="$ICONS_DIR/${slug}.png"
  if [ -n "$icon_src" ]; then
    if [ -f "$icon_src" ]; then
      cp -f "$icon_src" "$icon_dest"
      icon_val="$icon_dest"
    elif command -v curl >/dev/null 2>&1; then
      if curl -fsSL --max-time 8 "$icon_src" -o "$icon_dest" 2>/dev/null && [ -s "$icon_dest" ]; then
        icon_val="$icon_dest"
      else
        rm -f "$icon_dest"
      fi
    fi
  elif command -v curl >/dev/null 2>&1; then
    local domain
    domain="$(sed -E 's|^https?://([^/]+).*|\1|' <<<"$url")"
    if curl -fsSL --max-time 6 "https://www.google.com/s2/favicons?domain=${domain}&sz=128" -o "$icon_dest" 2>/dev/null && [ -s "$icon_dest" ]; then
      icon_val="$icon_dest"
    else
      rm -f "$icon_dest"
    fi
  fi

  local desktop_file="$APPS_DIR/omarchy-webapp-${slug}.desktop"
  cat <<EOF > "$desktop_file"
[Desktop Entry]
Version=1.0
Name=${name}
Comment=${name} Web Application
Exec=sh -c 'omarchy-webapp launch "${url}"'
Terminal=false
Type=Application
Icon=${icon_val}
Categories=Network;WebBrowser;
StartupNotify=true
X-Omarchy-WebApp=true
EOF
  chmod 0644 "$desktop_file"

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
  fi

  omarchy-osd -i "info" -m "Installed WebApp: ${name}" 2>/dev/null || true
  printf '%s\n' "$desktop_file"
}

list_webapps() {
  local f name
  for f in "$APPS_DIR"/omarchy-webapp-*.desktop; do
    [ -f "$f" ] || continue
    name="$(awk -F'=' '/^Name=/ {print substr($0, 6); exit}' "$f")"
    printf '%s\t%s\n' "${name:-$(basename "$f")}" "$f"
  done
}

remove_webapp() {
  local from_hub=0
  if [ "${1:-}" = "--from-hub" ]; then
    from_hub=1
    shift
  fi
  local target="${1:-}"
  if [ -n "$target" ]; then
    local slug
    slug="$(slugify "$target")"
    rm -f "$APPS_DIR/omarchy-webapp-${slug}.desktop" "$ICONS_DIR/${slug}.png"
    omarchy-osd -i "info" -m "Removed WebApp: ${target}" 2>/dev/null || true
    exit 0
  fi

  local names=() files=() nm fl
  while IFS=$'\t' read -r nm fl; do
    [ -n "$fl" ] || continue
    names+=("$nm")
    files+=("$fl")
  done < <(list_webapps)

  if [ "${#files[@]}" -eq 0 ]; then
    omarchy-osd -i "info" -m "No custom WebApps installed" 2>/dev/null || true
    [ "$from_hub" -eq 1 ] && exit 10
    exit 0
  fi

  local args=(
    -dmenu -i -no-custom -format "i" -p "  Remove WebApp"
    -kb-move-char-back "Control+b"
    -kb-move-char-forward "Control+f"
    -kb-accept-entry "Return,KP_Enter,Right"
    -kb-custom-1 "Left"
  )
  [ -f "$HUB_RASI" ] && args+=(-theme "$HUB_RASI")

  local idx rc=0
  idx="$(printf '%s\n' "${names[@]}" | rofi "${args[@]}")" || rc=$?
  if [ "$rc" -eq 10 ]; then
    [ "$from_hub" -eq 1 ] && exit 10
    exit 0
  elif [ "$rc" -ne 0 ]; then
    exit 0
  fi
  if [[ "$idx" =~ ^[0-9]+$ ]] && [ "$idx" -lt "${#files[@]}" ]; then
    local chosen_file="${files[$idx]}"
    local chosen_name="${names[$idx]}"
    local base
    base="$(basename "$chosen_file" .desktop)"
    base="${base#omarchy-webapp-}"
    rm -f "$chosen_file" "$ICONS_DIR/${base}.png"
    if command -v update-desktop-database >/dev/null 2>&1; then
      update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
    fi
    omarchy-osd -i "info" -m "Removed WebApp: ${chosen_name}" 2>/dev/null || true
  fi
}

case "${1:-help}" in
  launch)  shift; launch_url "${1:-}" ;;
  install) shift; install_webapp "${1:-}" "${2:-}" "${3:-}" ;;
  remove)  shift; remove_webapp "${1:-}" ;;
  list)    list_webapps ;;
  *)
    echo "Usage: omarchy-webapp {launch <url>|install [name url [icon]]|remove [name]|list}" >&2
    exit 1
    ;;
esac
