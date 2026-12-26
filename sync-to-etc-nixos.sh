#!/usr/bin/env bash
# ==============================================================================
# sync-to-etc-nixos.sh — Install Nixy-dots directly into /etc/nixos
# Usage: sudo ~/nixy_dots/sync-to-etc-nixos.sh
# ==============================================================================
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  exec sudo "$0" "$@"
fi

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_DIR="/etc/nixos"
TARGET_USER="${SUDO_USER:-$(stat -c '%U' "$SRC_DIR")}"
TARGET_GROUP="$(id -gn "$TARGET_USER" 2>/dev/null || echo "users")"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6 || true)"
[ -n "$USER_HOME" ] || USER_HOME="/home/$TARGET_USER"

if [ "$SRC_DIR" = "$TARGET_DIR" ]; then
  echo "Already running inside $TARGET_DIR."
  exit 0
fi

# 1. Back up existing /etc/nixos (and preserve target PC's hardware-configuration.nix if present)
SAVED_HW=""
if [ -d "$TARGET_DIR" ] && [ ! -L "$TARGET_DIR" ]; then
  BACKUP_DIR="/etc/nixos.backup-$(date +%Y%m%d-%H%M%S)"
  cp -a "$TARGET_DIR" "$BACKUP_DIR"
  echo "Backed up existing /etc/nixos -> $BACKUP_DIR"
  if [ -f "$TARGET_DIR/hardware-configuration.nix" ]; then
    SAVED_HW="$(mktemp)"
    cp -a "$TARGET_DIR/hardware-configuration.nix" "$SAVED_HW"
  fi
elif [ -L "$TARGET_DIR" ]; then
  rm -f "$TARGET_DIR"
fi

mkdir -p "$TARGET_DIR"

# 2. Sync repository (including .git remote) into /etc/nixos (works with or without rsync)
if command -v rsync >/dev/null 2>&1; then
  rsync -a --delete "$SRC_DIR/" "$TARGET_DIR/"
else
  find "$TARGET_DIR" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  cp -a "$SRC_DIR/." "$TARGET_DIR/"
fi
if [ -n "$SAVED_HW" ] && [ -s "$SAVED_HW" ]; then
  cp -a "$SAVED_HW" "$TARGET_DIR/hardware-configuration.nix"
  rm -f "$SAVED_HW"
fi

# 3. Make /etc/nixos editable by the user without sudo & mark safe for root git
chown -R "$TARGET_USER:$TARGET_GROUP" "$TARGET_DIR"
if ! git config --system --get-all safe.directory 2>/dev/null | grep -qx "$TARGET_DIR"; then
  git config --system --add safe.directory "$TARGET_DIR"
fi

# 4. Point ~/.dotfiles -> /etc/nixos
ln -sfn "$TARGET_DIR" "$USER_HOME/.dotfiles"
chown -h "$TARGET_USER:$TARGET_GROUP" "$USER_HOME/.dotfiles"

echo "Installed into /etc/nixos (owned by $TARGET_USER:$TARGET_GROUP)!"
echo "  - Edit app dotfiles directly     : nvim /etc/nixos/config/<app>/..."
echo "  - Save live ~/.config & push     : /etc/nixos/save-configs.sh --push"
echo "  - Apply /etc/nixos/config live   : /etc/nixos/apply-configs.sh"
echo "  - Edit packages anytime (no sudo): nvim /etc/nixos/home.nix"
echo "  - Edit system config anytime     : nvim /etc/nixos/config.nix"
echo "  - Rebuild system                 : sudo nixos-rebuild switch --flake /etc/nixos#nixos"
