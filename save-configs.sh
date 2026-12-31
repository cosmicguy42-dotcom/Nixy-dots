#!/usr/bin/env bash
# ==============================================================================
# save-configs.sh — Sync live ~/.config/* edits into shared / profile config/
# Usage:
#   /etc/nixos/save-configs.sh                        # Sync all 19 configs (active/maxy)
#   /etc/nixos/save-configs.sh --profile nixy         # Sync shared -> config/ & shell -> profiles/nixy/config/
#   /etc/nixos/save-configs.sh --profile maxy         # Sync into config/
#   /etc/nixos/save-configs.sh nvim kitty tmux        # Sync specific app(s)
#   /etc/nixos/save-configs.sh --push                 # Sync, commit & git push
#   /etc/nixos/save-configs.sh -p "Update kitty conf" # Sync, commit msg & push
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SHARED_ROOT="$REPO_DIR/config"
NIXY_ROOT="$REPO_DIR/profiles/nixy/config"
SRC_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
PROFILE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/active-profile"

PROFILE=""
if [ -f "$PROFILE_FILE" ]; then
  PROFILE="$(tr -d '[:space:]' < "$PROFILE_FILE")"
fi
case "$PROFILE" in
  nixy|maxy) ;;
  *) PROFILE="maxy" ;;
esac

ALL_APPS=(
  nvim
  mango
  hypr
  kitty
  foot
  tmux
  quickshell
  waybar
  rofi
  omarchy
  matugen
  btop
  dunst
  fastfetch
  lazygit
  niri
  fish
  starship
  xcompose
)

DO_PUSH=0
CUSTOM_MSG=0
COMMIT_MSG=""
TARGETS=()

usage() {
  cat <<'EOF'
Usage: save-configs.sh [OPTIONS] [APP...]

Syncs any unsaved ~/.config/* files into /etc/nixos/config/ (shared apps) and
/etc/nixos/profiles/nixy/config/ (nixy desktop-shell surfaces when --profile nixy).
Files already symlinked directly to /etc/nixos/... are already live-synced and skipped cleanly.

Options:
  -P, --profile nixy|maxy  Target profile for desktop-shell configs (defaults to active-profile or maxy)
  -p, --push [MSG]         Stage config changes, git commit, and push to origin
  -m, --message MSG        Custom git commit message (implies --push)
  -h, --help               Show this help message
EOF
}

is_known_app() {
  local candidate="$1" a
  case "$candidate" in
    starship.toml|XCompose|.XCompose) return 0 ;;
  esac
  for a in "${ALL_APPS[@]}"; do
    [ "$a" = "$candidate" ] && return 0
  done
  [ -e "$SHARED_ROOT/$candidate" ] || [ -e "$SRC_CONFIG/$candidate" ]
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -P|--profile)
      if [ "$#" -lt 2 ]; then
        printf 'Error: %s requires nixy or maxy\n' "$1" >&2
        exit 1
      fi
      PROFILE="$2"
      shift 2
      ;;
    --profile=*)
      PROFILE="${1#--profile=}"
      shift
      ;;
    -p|--push)
      DO_PUSH=1
      shift
      if [ "$#" -gt 0 ] && [[ "$1" != -* ]] && ! is_known_app "$1"; then
        COMMIT_MSG="$1"
        CUSTOM_MSG=1
        shift
      fi
      ;;
    -m|--message)
      DO_PUSH=1
      if [ "$#" -lt 2 ]; then
        printf 'Error: %s requires a commit message\n' "$1" >&2
        exit 1
      fi
      COMMIT_MSG="$2"
      CUSTOM_MSG=1
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      TARGETS+=("$1")
      shift
      ;;
  esac
done

case "$PROFILE" in
  nixy)
    SHELL_DEST_ROOT="$NIXY_ROOT"
    [ "$CUSTOM_MSG" -eq 1 ] || COMMIT_MSG="Sync live nixy + shared dotfiles"
    ;;
  maxy)
    SHELL_DEST_ROOT="$SHARED_ROOT"
    [ "$CUSTOM_MSG" -eq 1 ] || COMMIT_MSG="Sync live maxy + shared dotfiles"
    ;;
  *)
    printf 'Error: invalid profile "%s" (expected nixy or maxy)\n' "$PROFILE" >&2
    exit 1
    ;;
esac

if [ "${#TARGETS[@]}" -eq 0 ]; then
  TARGETS=("${ALL_APPS[@]}")
  for extra_path in "$SHARED_ROOT"/*; do
    [ -e "$extra_path" ] || continue
    extra_name="$(basename "$extra_path")"
    case "$extra_name" in
      starship.toml|XCompose) continue ;;
    esac
    already=0
    for existing in "${TARGETS[@]}"; do
      if [ "$existing" = "$extra_name" ]; then
        already=1
        break
      fi
    done
    [ "$already" -eq 0 ] && TARGETS+=("$extra_name")
  done
fi

is_nix_store_link() {
  local p="$1" target
  [ -L "$p" ] || return 1
  target="$(readlink "$p" 2>/dev/null || true)"
  case "$target" in
    /nix/store/*) return 0 ;;
    *) return 1 ;;
  esac
}

copy_clean_file() {
  local src="$1" dst="$2" mode="0644" tmp_json
  [ -e "$src" ] || return 0
  if [ "$src" -ef "$dst" ]; then
    return 0
  fi
  if is_nix_store_link "$src" && [ -f "$dst" ]; then
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -x "$src" ] || [[ "$src" == *.sh ]]; then
    mode="0755"
  fi
  install -m "$mode" "$src" "$dst"
  case "$dst" in
    *.fish)
      sed -i "s|${HOME}|\\\$HOME|g" "$dst"
      ;;
    *.kdl)
      sed -i -E "s#\"~/.local/bin/(swww-daemon|quickshell-bar|omarchy-[a-z0-9-]+|cycle-wallpaper|set-theme)\"#\"\1\"#g; s#${HOME}#~#g" "$dst"
      ;;
    */omarchy/palettes.json)
      if command -v jq >/dev/null 2>&1 && jq -e . "$dst" >/dev/null 2>&1; then
        tmp_json="$(mktemp)"
        jq . "$dst" > "$tmp_json"
        install -m 0644 "$tmp_json" "$dst"
        rm -f "$tmp_json"
      fi
      ;;
    *.jsonc)
      sed -i "s|\\\$HOME/.local/bin/||g; s|${HOME}|\\\$HOME|g" "$dst"
      ;;
    */mango/config.conf)
      sed -i "s|~/.local/bin/||g; s|${HOME}|~|g" "$dst"
      ;;
    */hypr/hyprland.lua)
      sed -i -E "s#\\\$HOME/\\.local/bin/(swww-daemon|quickshell-bar|omarchy-[a-z0-9-]+|cycle-wallpaper|set-theme)#\1#g; s#${HOME}#~#g" "$dst"
      ;;
    *.conf|*.ini|*.rasi|*.toml|*.yml|*.yaml|*.lua|*.qml|*.sh)
      sed -i "s|${HOME}|~|g" "$dst"
      ;;
  esac
}

sync_tree() {
  local src_dir="$1" dst_dir="$2"
  shift 2
  [ -d "$src_dir" ] || return 0
  if [ "$src_dir" -ef "$dst_dir" ]; then
    return 0
  fi
  mkdir -p "$dst_dir"

  local src rel base skip pat
  while IFS= read -r src; do
    rel="${src#"$src_dir"/}"
    base="$(basename "$src")"
    skip=0
    case "$base" in
      *.backup|*.hm-bak|*.save|*.swp|*~|.DS_Store)
        skip=1
        ;;
    esac
    for pat in "$@"; do
      # shellcheck disable=SC2254
      case "$rel" in
        $pat)
          skip=1
          break
          ;;
      esac
    done
    [ "$skip" -eq 1 ] && continue
    copy_clean_file "$src" "$dst_dir/$rel"
  done < <(find "$src_dir" -maxdepth 4 \( -type f -o -type l \) | sort)
}

synced_count=0

for app in "${TARGETS[@]}"; do
  case "$app" in
    nvim)
      sync_tree "$SRC_CONFIG/nvim" "$SHARED_ROOT/nvim" \
        "lazy-lock.json" \
        "theme-state.json" \
        ".theme_state*" \
        "lua/config/saved_theme.lua" \
        ".git/*" \
        "plugin/*"
      synced_count=$((synced_count + 1))
      ;;
    mango)
      sync_tree "$SRC_CONFIG/mango" "$SHELL_DEST_ROOT/mango" \
        "omarchy-colors.conf"
      synced_count=$((synced_count + 1))
      ;;
    hypr)
      sync_tree "$SRC_CONFIG/hypr" "$SHELL_DEST_ROOT/hypr" \
        "omarchy-colors*" \
        "scripts/*"
      synced_count=$((synced_count + 1))
      ;;
    kitty)
      sync_tree "$SRC_CONFIG/kitty" "$SHARED_ROOT/kitty" \
        "current-theme.conf"
      synced_count=$((synced_count + 1))
      ;;
    foot)
      sync_tree "$SRC_CONFIG/foot" "$SHARED_ROOT/foot" \
        "current-theme.ini" \
        "omarchy-colors.ini"
      synced_count=$((synced_count + 1))
      ;;
    tmux)
      copy_clean_file "$SRC_CONFIG/tmux/tmux.conf" "$SHARED_ROOT/tmux/tmux.conf"
      synced_count=$((synced_count + 1))
      ;;
    quickshell)
      sync_tree "$SRC_CONFIG/quickshell" "$SHELL_DEST_ROOT/quickshell" \
        "colors.json"
      synced_count=$((synced_count + 1))
      ;;
    waybar)
      sync_tree "$SRC_CONFIG/waybar" "$SHELL_DEST_ROOT/waybar" \
        "config"
      synced_count=$((synced_count + 1))
      ;;
    rofi)
      sync_tree "$SRC_CONFIG/rofi" "$SHELL_DEST_ROOT/rofi" \
        "omarchy-colors.rasi"
      synced_count=$((synced_count + 1))
      ;;
    omarchy)
      copy_clean_file "$SRC_CONFIG/omarchy/palettes.json" "$SHARED_ROOT/omarchy/palettes.json"
      copy_clean_file "$SRC_CONFIG/omarchy/wallpaper-picker/shell.qml" "$SHARED_ROOT/omarchy/wallpaper-picker/shell.qml"
      synced_count=$((synced_count + 1))
      ;;
    matugen)
      sync_tree "$SRC_CONFIG/matugen" "$SHARED_ROOT/matugen"
      synced_count=$((synced_count + 1))
      ;;
    btop)
      copy_clean_file "$SRC_CONFIG/btop/btop.conf" "$SHARED_ROOT/btop/btop.conf"
      synced_count=$((synced_count + 1))
      ;;
    dunst)
      copy_clean_file "$SRC_CONFIG/dunst/dunstrc" "$SHELL_DEST_ROOT/dunst/dunstrc"
      synced_count=$((synced_count + 1))
      ;;
    fastfetch)
      copy_clean_file "$SRC_CONFIG/fastfetch/config.jsonc" "$SHARED_ROOT/fastfetch/config.jsonc"
      synced_count=$((synced_count + 1))
      ;;
    lazygit)
      copy_clean_file "$SRC_CONFIG/lazygit/config.yml" "$SHARED_ROOT/lazygit/config.yml"
      synced_count=$((synced_count + 1))
      ;;
    niri)
      sync_tree "$SRC_CONFIG/niri" "$SHELL_DEST_ROOT/niri"
      synced_count=$((synced_count + 1))
      ;;
    fish)
      copy_clean_file "$SRC_CONFIG/fish/config.fish" "$SHARED_ROOT/fish/config.fish"
      synced_count=$((synced_count + 1))
      ;;
    starship|starship.toml)
      copy_clean_file "$SRC_CONFIG/starship.toml" "$SHARED_ROOT/starship.toml"
      synced_count=$((synced_count + 1))
      ;;
    xcompose|XCompose|.XCompose)
      copy_clean_file "$HOME/.XCompose" "$SHARED_ROOT/XCompose"
      synced_count=$((synced_count + 1))
      ;;
    *)
      if [ -d "$SRC_CONFIG/$app" ]; then
        sync_tree "$SRC_CONFIG/$app" "$SHARED_ROOT/$app"
        synced_count=$((synced_count + 1))
      elif [ -f "$SRC_CONFIG/$app" ]; then
        copy_clean_file "$SRC_CONFIG/$app" "$SHARED_ROOT/$app"
        synced_count=$((synced_count + 1))
      else
        printf 'Unknown config target: %s\n' "$app" >&2
        exit 1
      fi
      ;;
  esac
done

printf 'Synced %d [%s] config group(s) (shared -> %s, shell -> %s)\n' \
  "$synced_count" "$PROFILE" "$SHARED_ROOT" "$SHELL_DEST_ROOT"

if [ "$DO_PUSH" -eq 1 ]; then
  git -C "$REPO_DIR" add -A "$SHARED_ROOT" "$NIXY_ROOT"
  if ! git -C "$REPO_DIR" diff --cached --quiet; then
    git -C "$REPO_DIR" commit -m "$COMMIT_MSG"
    git -C "$REPO_DIR" push
    printf 'Committed & pushed [%s] dotfile updates to remote!\n' "$PROFILE"
  else
    printf 'No config changes to commit; pushing any unpushed commits...\n'
    git -C "$REPO_DIR" push
  fi
else
  printf 'Next: %s/save-configs.sh --profile %s --push  OR  %s\n' "$REPO_DIR" "$PROFILE" "$PROFILE"
fi
