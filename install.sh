#!/usr/bin/env bash
# ==============================================================================
# install.sh — Full Automated Nixy-dots Setup in Minutes
#
# One-command bootstrap on any fresh NixOS machine:
#   nix-shell -p git --run "git clone https://github.com/cosmicguy42-dotcom/Nixy-dots.git ~/nixy_dots && ~/nixy_dots/install.sh"
# ==============================================================================
set -euo pipefail

SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET_DIR="/etc/nixos"

OPT_USER=""
OPT_HOST=""
OPT_GPU=""
NO_SWITCH=0
DRY_RUN=0

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Automatically detects your username, hostname, GPU profile, and PCI bus IDs,
installs Nixy-dots into /etc/nixos (preserving hardware-configuration.nix),
copies all 19 app configs into ~/.config/, and runs nixos-rebuild switch.

Options:
  --user <username>     Override target username (default: auto-detect)
  --host <hostname>     Override NixOS hostname (default: auto-detect)
  --gpu <profile>       Override GPU profile:
                        intel-nvidia-prime | nvidia | amd | intel | generic
  --no-switch           Sync /etc/nixos & ~/.config without running nixos-rebuild
  -n, --dry-run         Detect hardware & preview actions without modifying files
  -h, --help            Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user)
      [ "$#" -ge 2 ] || { printf 'Error: --user requires an argument\n' >&2; exit 1; }
      OPT_USER="$2"
      shift 2
      ;;
    --host)
      [ "$#" -ge 2 ] || { printf 'Error: --host requires an argument\n' >&2; exit 1; }
      OPT_HOST="$2"
      shift 2
      ;;
    --gpu)
      [ "$#" -ge 2 ] || { printf 'Error: --gpu requires an argument\n' >&2; exit 1; }
      OPT_GPU="$2"
      shift 2
      ;;
    --no-switch)
      NO_SWITCH=1
      shift
      ;;
    -n|--dry-run)
      DRY_RUN=1
      NO_SWITCH=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

# ------------------------------------------------------------------------------
# 1. Auto-detect User, Home Directory & Hostname
# ------------------------------------------------------------------------------
detect_user() {
  if [ -n "$OPT_USER" ]; then
    printf '%s\n' "$OPT_USER"
    return 0
  fi
  if [ -n "${SUDO_USER:-}" ] && [ "${SUDO_USER}" != "root" ]; then
    printf '%s\n' "$SUDO_USER"
    return 0
  fi
  local cur
  cur="$(id -un)"
  if [ "$cur" != "root" ]; then
    printf '%s\n' "$cur"
    return 0
  fi
  awk -F: '$3 >= 1000 && $3 < 65534 { print $1; exit }' /etc/passwd
}

detect_host() {
  if [ -n "$OPT_HOST" ]; then
    printf '%s\n' "$OPT_HOST"
    return 0
  fi
  local h=""
  if command -v hostnamectl >/dev/null 2>&1; then
    h="$(hostnamectl --static 2>/dev/null || true)"
  fi
  if [ -z "$h" ] && command -v hostname >/dev/null 2>&1; then
    h="$(hostname 2>/dev/null || true)"
  fi
  if [ -z "$h" ] && [ -r /etc/hostname ]; then
    h="$(head -n 1 /etc/hostname 2>/dev/null || true)"
  fi
  h="${h%%.*}"
  printf '%s\n' "${h:-nixos}"
}

# Convert sysfs PCI BDF (e.g. 0000:00:02.0 or 0000:01:00.0) -> NixOS PCI:B:D:F
bdf_to_nixos_pci() {
  local bdf="$1" rest bus_hex dev_hex fn_hex
  rest="${bdf#*:}"
  bus_hex="${rest%%:*}"
  rest="${rest#*:}"
  dev_hex="${rest%%.*}"
  fn_hex="${rest#*.}"
  printf 'PCI:%d:%d:%d\n' "$((16#$bus_hex))" "$((16#$dev_hex))" "$((16#$fn_hex))"
}

# ------------------------------------------------------------------------------
# 2. Auto-detect GPU Profile & PCI Bus IDs via /sys/bus/pci/devices
# ------------------------------------------------------------------------------
INTEL_BDF=""
NVIDIA_BDF=""
HAS_INTEL=0
HAS_NVIDIA=0
HAS_AMD=0

for dev_dir in /sys/bus/pci/devices/*; do
  [ -r "$dev_dir/class" ] && [ -r "$dev_dir/vendor" ] || continue
  cls="$(cat "$dev_dir/class" 2>/dev/null || true)"
  case "$cls" in
    0x0300*|0x0302*|0x0380*)
      ven="$(cat "$dev_dir/vendor" 2>/dev/null || true)"
      bdf="$(basename "$dev_dir")"
      case "$ven" in
        0x8086)
          HAS_INTEL=1
          [ -n "$INTEL_BDF" ] || INTEL_BDF="$bdf"
          ;;
        0x10de)
          HAS_NVIDIA=1
          [ -n "$NVIDIA_BDF" ] || NVIDIA_BDF="$bdf"
          ;;
        0x1002|0x1022)
          HAS_AMD=1
          ;;
      esac
      ;;
  esac
done

INTEL_BUS_ID="PCI:0:2:0"
NVIDIA_BUS_ID="PCI:1:0:0"
[ -n "$INTEL_BDF" ] && INTEL_BUS_ID="$(bdf_to_nixos_pci "$INTEL_BDF")"
[ -n "$NVIDIA_BDF" ] && NVIDIA_BUS_ID="$(bdf_to_nixos_pci "$NVIDIA_BDF")"

if [ -n "$OPT_GPU" ]; then
  GPU_PROFILE="$OPT_GPU"
elif [ "$HAS_INTEL" -eq 1 ] && [ "$HAS_NVIDIA" -eq 1 ]; then
  GPU_PROFILE="intel-nvidia-prime"
elif [ "$HAS_NVIDIA" -eq 1 ]; then
  GPU_PROFILE="nvidia"
elif [ "$HAS_AMD" -eq 1 ]; then
  GPU_PROFILE="amd"
elif [ "$HAS_INTEL" -eq 1 ]; then
  GPU_PROFILE="intel"
else
  GPU_PROFILE="generic"
fi

case "$GPU_PROFILE" in
  intel-nvidia-prime|nvidia|amd|intel|generic) ;;
  *)
    printf 'Error: unsupported GPU profile "%s"\n' "$GPU_PROFILE" >&2
    exit 1
    ;;
esac

TARGET_USER="$(detect_user)"
if [ -z "$TARGET_USER" ]; then
  printf 'Error: could not determine target username (pass --user <name>)\n' >&2
  exit 1
fi
TARGET_GROUP="$(id -gn "$TARGET_USER" 2>/dev/null || echo "users")"
USER_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6 || true)"
[ -n "$USER_HOME" ] || USER_HOME="/home/$TARGET_USER"
TARGET_HOST="$(detect_host)"

printf '==============================================================\n'
printf '  Nixy-dots Automated Installer\n'
printf '==============================================================\n'
printf '  Source Repo   : %s\n' "$SRC_DIR"
printf '  Target Flake  : %s#%s\n' "$TARGET_DIR" "$TARGET_HOST"
printf '  Target User   : %s (%s)\n' "$TARGET_USER" "$USER_HOME"
printf '  GPU Profile   : %s\n' "$GPU_PROFILE"
if [ "$GPU_PROFILE" = "intel-nvidia-prime" ]; then
  printf '  Intel Bus ID  : %s (%s)\n' "$INTEL_BUS_ID" "${INTEL_BDF:-default}"
  printf '  NVIDIA Bus ID : %s (%s)\n' "$NVIDIA_BUS_ID" "${NVIDIA_BDF:-default}"
fi
printf '==============================================================\n'

if [ "$DRY_RUN" -eq 1 ]; then
  printf '[dry-run] 1. Sync %s -> %s (preserving /etc/nixos/hardware-configuration.nix)\n' "$SRC_DIR" "$TARGET_DIR"
  printf '[dry-run] 2. Update flake.nix: host="%s", username="%s", gpuProfile="%s", intelBusId="%s", nvidiaBusId="%s"\n' \
    "$TARGET_HOST" "$TARGET_USER" "$GPU_PROFILE" "$INTEL_BUS_ID" "$NVIDIA_BUS_ID"
  printf '[dry-run] 3. Deploy %s/config/* -> %s/.config/* and link %s/.dotfiles -> %s\n' \
    "$TARGET_DIR" "$USER_HOME" "$USER_HOME" "$TARGET_DIR"
  printf '[dry-run] 4. Stage git & run: sudo nixos-rebuild switch --flake "%s#%s" --extra-experimental-features "nix-command flakes"\n' \
    "$TARGET_DIR" "$TARGET_HOST"
  printf '[dry-run] 5. Bootstrap Tokyo Night theme & LazyVim plugins if needed\n'
  exit 0
fi

run_as_user() {
  if [ "$(id -un)" = "$TARGET_USER" ]; then
    "$@"
  else
    sudo -u "$TARGET_USER" env HOME="$USER_HOME" USER="$TARGET_USER" "$@"
  fi
}

# ------------------------------------------------------------------------------
# 3. Sync Repo into /etc/nixos (Preserving Machine hardware-configuration.nix)
# ------------------------------------------------------------------------------
if [ "$SRC_DIR" != "$TARGET_DIR" ]; then
  sudo env SUDO_USER="$TARGET_USER" "$SRC_DIR/sync-to-etc-nixos.sh"
else
  if [ ! -w "$TARGET_DIR" ]; then
    sudo chown -R "$TARGET_USER:$TARGET_GROUP" "$TARGET_DIR"
  fi
  run_as_user ln -sfn "$TARGET_DIR" "$USER_HOME/.dotfiles"
fi

if [ ! -f "$TARGET_DIR/hardware-configuration.nix" ]; then
  printf 'Generating /etc/nixos/hardware-configuration.nix via nixos-generate-config...\n'
  sudo nixos-generate-config --show-hardware-config | sudo tee "$TARGET_DIR/hardware-configuration.nix" >/dev/null
  sudo chown "$TARGET_USER:$TARGET_GROUP" "$TARGET_DIR/hardware-configuration.nix"
fi

# ------------------------------------------------------------------------------
# 4. Patch Machine Settings in /etc/nixos/flake.nix
# ------------------------------------------------------------------------------
sed -i -E \
  -e "s|^([[:space:]]*host[[:space:]]*=[[:space:]]*\")[^\"]*(\";)|\1${TARGET_HOST}\2|" \
  -e "s|^([[:space:]]*username[[:space:]]*=[[:space:]]*\")[^\"]*(\";)|\1${TARGET_USER}\2|" \
  -e "s|^([[:space:]]*gpuProfile[[:space:]]*=[[:space:]]*\")[^\"]*(\";)|\1${GPU_PROFILE}\2|" \
  -e "s|^([[:space:]]*intelBusId[[:space:]]*=[[:space:]]*\")[^\"]*(\";)|\1${INTEL_BUS_ID}\2|" \
  -e "s|^([[:space:]]*nvidiaBusId[[:space:]]*=[[:space:]]*\")[^\"]*(\";)|\1${NVIDIA_BUS_ID}\2|" \
  "$TARGET_DIR/flake.nix"

# ------------------------------------------------------------------------------
# 5. Deploy /etc/nixos/config/* -> ~/.config/* Immediately
# ------------------------------------------------------------------------------
run_as_user mkdir -p \
  "$USER_HOME/.config" \
  "$USER_HOME/Pictures/wallpaper" \
  "$USER_HOME/Pictures/Wallpapers" \
  "$USER_HOME/Pictures/Screenshots"
run_as_user "$TARGET_DIR/apply-configs.sh"

# ------------------------------------------------------------------------------
# 6. Stage Flake Files & Rebuild System
# ------------------------------------------------------------------------------
run_as_user git -C "$TARGET_DIR" add -A

if [ "$NO_SWITCH" -eq 1 ]; then
  printf 'Prepared %s and %s/.config (--no-switch set; skipping nixos-rebuild).\n' "$TARGET_DIR" "$USER_HOME"
  printf 'Run when ready: sudo nixos-rebuild switch --flake "%s#%s" --extra-experimental-features "nix-command flakes"\n' "$TARGET_DIR" "$TARGET_HOST"
  exit 0
fi

sudo nixos-rebuild switch --flake "${TARGET_DIR}#${TARGET_HOST}" --extra-experimental-features "nix-command flakes"

# ------------------------------------------------------------------------------
# 7. Post-Switch Bootstrap (Default Theme + Headless LazyVim Plugin Sync)
# ------------------------------------------------------------------------------
USER_PATH="$USER_HOME/.local/bin:/etc/profiles/per-user/$TARGET_USER/bin:/run/current-system/sw/bin:$PATH"

if [ ! -f "$USER_HOME/.config/current-theme/colors.json" ]; then
  run_as_user env PATH="$USER_PATH" sh -c 'command -v omarchy-theme >/dev/null 2>&1 && omarchy-theme set --no-notify tokyo-night || true'
fi

if [ ! -d "$USER_HOME/.local/share/nvim/lazy/lazy.nvim" ]; then
  printf 'Bootstrapping Neovim LazyVim plugins...\n'
  run_as_user env PATH="$USER_PATH" sh -c 'command -v nvim >/dev/null 2>&1 && nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1 || true'
fi

printf '\nSetup complete! Log into Hyprland or Mango from SDDM (or press Super+Space).\n'
