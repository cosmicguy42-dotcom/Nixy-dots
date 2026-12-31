#!/usr/bin/env bash
# ==============================================================================
# apply-configs.sh — Symlink /etc/nixos/config/* (+ nixy overlay) -> ~/.config/*
# Usage:
#   /etc/nixos/apply-configs.sh                        # Symlink active/maxy profile
#   /etc/nixos/apply-configs.sh --profile nixy         # Symlink shared + nixy shell
#   /etc/nixos/apply-configs.sh --profile maxy         # Symlink shared + maxy shell
#   /etc/nixos/apply-configs.sh nvim kitty quickshell  # Symlink specific app(s) only
#   /etc/nixos/apply-configs.sh --dry-run              # Preview symlinks & pruning
# ==============================================================================
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
SHARED_ROOT="$REPO_DIR/config"
NIXY_ROOT="$REPO_DIR/profiles/nixy/config"
DEST_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
MANIFEST_FILE="$STATE_DIR/deployed-manifest.txt"
PROFILE_FILE="$STATE_DIR/active-profile"

PROFILE=""
if [ -f "$PROFILE_FILE" ]; then
  PROFILE="$(tr -d '[:space:]' < "$PROFILE_FILE")"
fi
case "$PROFILE" in
  nixy|maxy) ;;
  *) PROFILE="maxy" ;;
esac

DRY_RUN=0
TARGETS=()

usage() {
  cat <<'EOF'
Usage: apply-configs.sh [OPTIONS] [APP...]

Symlinks shared /etc/nixos/config/* (with ~/.config/nvim -> /etc/nixos/config/nvim)
and profile-specific desktop-shell configs (/etc/nixos/profiles/nixy/config/* for nixy,
/etc/nixos/config/* for maxy) into ~/.config/* (and ~/.XCompose), pruning stale symlinks
left behind by previous profiles via ~/.local/state/omarchy/deployed-manifest.txt.

Options:
  -P, --profile nixy|maxy  Select profile (defaults to ~/.local/state/omarchy/active-profile or maxy)
  -n, --dry-run            Show what would be linked/removed without modifying files
  -h, --help               Show this help message
EOF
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

case "$PROFILE" in
  nixy|maxy) ;;
  *)
    printf 'Error: invalid profile "%s" (expected nixy or maxy)\n' "$PROFILE" >&2
    exit 1
    ;;
esac

if [ ! -d "$SHARED_ROOT" ]; then
  printf 'Error: shared config directory not found: %s\n' "$SHARED_ROOT" >&2
  exit 1
fi

is_protected_rel() {
  case "$1" in
    nvim|nvim/*|\
    fish/fish_variables|fish/fish_plugins|fish/functions/*|fish/completions/*|\
    quickshell/colors.json|rofi/omarchy-colors.rasi|dunst/dunstrc.d/99-omarchy-theme.conf|\
    mango/omarchy-colors.conf|hypr/omarchy-colors.lua|hypr/omarchy-colors.conf|\
    kitty/current-theme.conf|foot/current-theme.ini|foot/omarchy-colors.ini|\
    btop/themes/current.theme|btop/themes/omarchy.theme)
      return 0
      ;;
    *)
      return 1
      ;;
  esac
}

resolve_app_src() {
  local app="$1"
  if [ "$app" = "nvim" ]; then
    printf '%s\n' "$SHARED_ROOT/nvim"
    return 0
  fi
  if [ "$PROFILE" = "nixy" ] && [ -e "$NIXY_ROOT/$app" ]; then
    printf '%s\n' "$NIXY_ROOT/$app"
    return 0
  fi
  printf '%s\n' "$SHARED_ROOT/$app"
}

has_effective_src() {
  local rel="$1" top
  top="${rel%%/*}"
  if [ "$top" = "nvim" ]; then
    [ -d "$SHARED_ROOT/nvim" ]
    return $?
  fi
  if [ "$PROFILE" = "nixy" ] && [ -e "$NIXY_ROOT/$top" ]; then
    [ -e "$NIXY_ROOT/$rel" ]
    return $?
  fi
  [ -e "$SHARED_ROOT/$rel" ]
}

prune_rel() {
  local rel="$1" dst dst_parent
  [ -n "$rel" ] || return 0
  if is_protected_rel "$rel"; then
    return 0
  fi
  if has_effective_src "$rel"; then
    return 0
  fi
  if [ "$rel" = "XCompose" ]; then
    dst="$HOME/.XCompose"
  else
    dst="$DEST_CONFIG/$rel"
  fi
  if [ -L "$dst" ] || [ -f "$dst" ]; then
    if [ "$DRY_RUN" -eq 1 ]; then
      printf '[dry-run] rm -f %s\n' "$dst"
      return 0
    fi
    rm -f "$dst"
    dst_parent="$(dirname "$dst")"
    while [ "$dst_parent" != "$DEST_CONFIG" ] && [ "$dst_parent" != "$HOME" ] && [ "$dst_parent" != "/" ]; do
      rmdir "$dst_parent" 2>/dev/null || break
      dst_parent="$(dirname "$dst_parent")"
    done
  fi
}

DEPLOYED_RELS=()

link_one() {
  local src="$1" dst="$2" rel="$3" dst_dir cur
  [ -f "$src" ] || return 0
  DEPLOYED_RELS+=("$rel")
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] ln -sfn %s -> %s\n' "$src" "$dst"
    return 0
  fi
  dst_dir="$(dirname "$dst")"
  cur="$dst_dir"
  while [ "$cur" != "$DEST_CONFIG" ] && [ "$cur" != "$HOME" ] && [ "$cur" != "/" ]; do
    if [ -L "$cur" ]; then
      rm -f "$cur"
    fi
    cur="$(dirname "$cur")"
  done
  mkdir -p "$dst_dir"
  if [ -d "$dst" ] && [ ! -L "$dst" ]; then
    rm -rf "$dst"
  fi
  ln -sfn "$src" "$dst"
}

link_nvim() {
  local src_dir="$SHARED_ROOT/nvim" dst_dir="$DEST_CONFIG/nvim" nvf nvrel
  [ -d "$src_dir" ] || return 0
  DEPLOYED_RELS+=("nvim")
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '[dry-run] ln -sfn %s -> %s\n' "$src_dir" "$dst_dir"
    return 0
  fi
  mkdir -p "$DEST_CONFIG"
  if [ -d "$dst_dir" ] && [ ! -L "$dst_dir" ]; then
    while IFS= read -r nvf; do
      nvrel="${nvf#"$dst_dir"/}"
      case "$nvrel" in
        *.hm-bak|*.backup|*.swp|*~) continue ;;
      esac
      if [ ! -e "$src_dir/$nvrel" ]; then
        mkdir -p "$(dirname "$src_dir/$nvrel")"
        cp -a "$nvf" "$src_dir/$nvrel"
      fi
    done < <(find "$dst_dir" -type f)
    rm -rf "$dst_dir"
  fi
  ln -sfn "$src_dir" "$dst_dir"
}

link_dir() {
  local sdir="$1" ddir="$2" prefix="$3" src rel
  [ -d "$sdir" ] || return 0
  if [ "$DRY_RUN" -eq 0 ] && [ -L "$ddir" ]; then
    rm -f "$ddir"
  fi
  while IFS= read -r src; do
    rel="${src#"$sdir"/}"
    link_one "$src" "$ddir/$rel" "$prefix/$rel"
  done < <(find "$sdir" -type f | sort)
}

deploy_entry() {
  local app="$1" src_entry
  case "$app" in
    nvim)
      link_nvim
      ;;
    starship|starship.toml)
      src_entry="$(resolve_app_src "starship.toml")"
      link_one "$src_entry" "$DEST_CONFIG/starship.toml" "starship.toml"
      ;;
    xcompose|XCompose|.XCompose)
      src_entry="$(resolve_app_src "XCompose")"
      link_one "$src_entry" "$HOME/.XCompose" "XCompose"
      ;;
    *)
      src_entry="$(resolve_app_src "$app")"
      if [ -f "$src_entry" ]; then
        link_one "$src_entry" "$DEST_CONFIG/$app" "$app"
      elif [ -d "$src_entry" ]; then
        if [ "$app" = "waybar" ] && [ "$DRY_RUN" -eq 0 ] && [ -L "$DEST_CONFIG/waybar/config" ]; then
          case "$(readlink "$DEST_CONFIG/waybar/config" 2>/dev/null || true)" in
            /nix/store/*) rm -f "$DEST_CONFIG/waybar/config" ;;
          esac
        fi
        link_dir "$src_entry" "$DEST_CONFIG/$app" "$app"
      else
        printf 'Unknown config target: %s (in profile %s)\n' "$app" "$PROFILE" >&2
        exit 1
      fi
      ;;
  esac
}

if [ "${#TARGETS[@]}" -eq 0 ]; then
  if [ -f "$MANIFEST_FILE" ]; then
    while IFS= read -r old_rel; do
      prune_rel "$old_rel"
    done < "$MANIFEST_FILE"
  else
    if [ -d "$NIXY_ROOT" ]; then
      while IFS= read -r fb_file; do
        prune_rel "${fb_file#"$NIXY_ROOT"/}"
      done < <(find "$NIXY_ROOT" -type f | sort)
    fi
    while IFS= read -r fb_file; do
      prune_rel "${fb_file#"$SHARED_ROOT"/}"
    done < <(find "$SHARED_ROOT" -type f | sort)
  fi

  ALL_ENTRIES=()
  while IFS= read -r entry_name; do
    [ -n "$entry_name" ] && ALL_ENTRIES+=("$entry_name")
  done < <(
    {
      for e in "$SHARED_ROOT"/*; do
        [ -e "$e" ] && basename "$e"
      done
      if [ "$PROFILE" = "nixy" ] && [ -d "$NIXY_ROOT" ]; then
        for e in "$NIXY_ROOT"/*; do
          [ -e "$e" ] && basename "$e"
        done
      fi
    } | sort -u
  )

  for entry_name in "${ALL_ENTRIES[@]}"; do
    deploy_entry "$entry_name"
  done

  if [ "$DRY_RUN" -eq 0 ]; then
    mkdir -p "$STATE_DIR"
    tmp_manifest="$(mktemp "$STATE_DIR/.manifest.XXXXXX")"
    printf '%s\n' "${DEPLOYED_RELS[@]}" > "$tmp_manifest"
    chmod 0644 "$tmp_manifest"
    mv -f "$tmp_manifest" "$MANIFEST_FILE"
    printf '%s\n' "$PROFILE" > "$PROFILE_FILE"
  fi

  printf 'Linked all [%s] configs (shared: %s%s) -> %s\n' \
    "$PROFILE" "$SHARED_ROOT" \
    "$(if [ "$PROFILE" = "nixy" ]; then printf ', overlay: %s' "$NIXY_ROOT"; fi)" \
    "$DEST_CONFIG"
  exit 0
fi

for app in "${TARGETS[@]}"; do
  if [ -f "$MANIFEST_FILE" ] && [ "$app" != "nvim" ]; then
    while IFS= read -r old_rel; do
      [[ "$old_rel" == "$app"/* ]] && prune_rel "$old_rel"
    done < "$MANIFEST_FILE"
  fi
  deploy_entry "$app"
done

if [ "$DRY_RUN" -eq 0 ] && [ -f "$MANIFEST_FILE" ] && [ "${#DEPLOYED_RELS[@]}" -gt 0 ]; then
  tmp_manifest="$(mktemp "$STATE_DIR/.manifest.XXXXXX")"
  {
    while IFS= read -r old_rel; do
      [ -n "$old_rel" ] || continue
      if [ "$old_rel" = "XCompose" ]; then
        [ -e "$HOME/.XCompose" ] && printf '%s\n' "$old_rel"
      else
        [ -e "$DEST_CONFIG/$old_rel" ] && printf '%s\n' "$old_rel"
      fi
    done < "$MANIFEST_FILE"
    printf '%s\n' "${DEPLOYED_RELS[@]}"
  } | sort -u > "$tmp_manifest"
  chmod 0644 "$tmp_manifest"
  mv -f "$tmp_manifest" "$MANIFEST_FILE"
fi

printf 'Linked %d [%s] config group(s) -> %s\n' "${#TARGETS[@]}" "$PROFILE" "$DEST_CONFIG"
