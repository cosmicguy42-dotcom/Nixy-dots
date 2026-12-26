#!/usr/bin/env bash
# ==============================================================================
# apply-configs.sh — Instantly apply /etc/nixos/config/* -> ~/.config/*
# Usage:
#   /etc/nixos/apply-configs.sh                 # Apply all 19 config groups
#   /etc/nixos/apply-configs.sh nvim kitty tmux # Apply specific app(s) only
#   /etc/nixos/apply-configs.sh --dry-run       # Preview without writing files
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SRC_ROOT="$REPO_DIR/config"
DEST_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
DRY_RUN=0
TARGETS=()

usage() {
  cat <<'EOF'
Usage: apply-configs.sh [OPTIONS] [APP...]

Instantly copies /etc/nixos/config/* into ~/.config/* (and XCompose -> ~/.XCompose)
as writable files without needing a full nixos-rebuild switch.

Options:
  -n, --dry-run   Show what would be installed without modifying files
  -h, --help      Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    -n|--dry-run)
      DRY_RUN=1
      shift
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

install_one() {
  local src="$1" dst="$2" mode="0644"
  [ -f "$src" ] || return 0
  if [ -x "$src" ] || [[ "$src" == *.sh ]]; then
    mode="0755"
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] install -m %s %s -> %s\n' "$mode" "$src" "$dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  if [ -L "$dst" ]; then
    rm -f "$dst"
  fi
  install -m "$mode" "$src" "$dst"
}

install_dir() {
  local sdir="$1" ddir="$2" src rel
  [ -d "$sdir" ] || return 0
  while IFS= read -r src; do
    rel="${src#"$sdir"/}"
    install_one "$src" "$ddir/$rel"
  done < <(find "$sdir" -type f | sort)
}

if [ "${#TARGETS[@]}" -eq 0 ]; then
  if [ "$DRY_RUN" -eq 0 ] && [ -L "$DEST_CONFIG/waybar/config" ]; then
    rm -f "$DEST_CONFIG/waybar/config"
  fi
  while IFS= read -r src; do
    rel="${src#"$SRC_ROOT"/}"
    if [ "$rel" = "XCompose" ]; then
      install_one "$src" "$HOME/.XCompose"
    else
      install_one "$src" "$DEST_CONFIG/$rel"
    fi
  done < <(find "$SRC_ROOT" -type f | sort)
  printf 'Applied all configs from %s -> %s\n' "$SRC_ROOT" "$DEST_CONFIG"
  exit 0
fi

for app in "${TARGETS[@]}"; do
  case "$app" in
    starship|starship.toml)
      install_one "$SRC_ROOT/starship.toml" "$DEST_CONFIG/starship.toml"
      ;;
    xcompose|XCompose|.XCompose)
      install_one "$SRC_ROOT/XCompose" "$HOME/.XCompose"
      ;;
    waybar)
      if [ "$DRY_RUN" -eq 0 ] && [ -L "$DEST_CONFIG/waybar/config" ]; then
        rm -f "$DEST_CONFIG/waybar/config"
      fi
      install_dir "$SRC_ROOT/waybar" "$DEST_CONFIG/waybar"
      ;;
    *)
      if [ -d "$SRC_ROOT/$app" ]; then
        install_dir "$SRC_ROOT/$app" "$DEST_CONFIG/$app"
      else
        printf 'Unknown config target: %s\n' "$app" >&2
        exit 1
      fi
      ;;
  esac
done

printf 'Applied %d config group(s) -> %s\n' "${#TARGETS[@]}" "$DEST_CONFIG"
