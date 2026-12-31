# ==============================================================================
# Module: theme.nix
# Symlinks shared /etc/nixos/config/* + profile-specific desktop-shell configs
# into ~/.config/* with zero-stale-file manifest tracking & session reload
# ==============================================================================

{
  config,
  lib,
  pkgs,
  desktopProfile ? "maxy",
  ...
}:

let
  cu = "${pkgs.coreutils}/bin";
  fu = "${pkgs.findutils}/bin";
in
{
  home.packages = with pkgs; [
    matugen
  ];

  # Prevent stale *.hm-bak files from ever clobbering repeated `nixos-rebuild switch` runs
  home.activation.omarchyCleanBackupClobbers =
    lib.hm.dag.entryBefore
      [
        "checkLinkTargets"
      ]
      ''
        $DRY_RUN_CMD ${fu}/find "$HOME/.config" "$HOME/.local/share" "$HOME/.icons" -maxdepth 4 -name '*.hm-bak' -delete 2>/dev/null || true
        $DRY_RUN_CMD ${cu}/rm -f "$HOME"/*.hm-bak "$HOME"/.*.hm-bak 2>/dev/null || true
      '';

  # Symlink shared /etc/nixos/config/* (with ~/.config/nvim -> /etc/nixos/config/nvim)
  # plus nixy desktop-shell overlay (/etc/nixos/profiles/nixy/config/*) when desktopProfile == "nixy",
  # pruning any stale files/symlinks left behind by a previous profile via deployed-manifest.txt
  home.activation.omarchyDeployConfigs =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
      ]
      ''
        repo_dir="''${OMARCHY_REPO_DIR:-/etc/nixos}"
        if [ ! -d "$repo_dir/config" ] && [ -d "$HOME/.dotfiles/config" ]; then
          repo_dir="$HOME/.dotfiles"
        fi
        shared_root="$repo_dir/config"
        nixy_root="$repo_dir/profiles/nixy/config"
        dest_config="''${XDG_CONFIG_HOME:-$HOME/.config}"
        profile="${desktopProfile}"

        state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
        manifest_file="$state_dir/deployed-manifest.txt"
        prev_profile_file="$state_dir/.prev-profile"
        active_profile_file="$state_dir/active-profile"

        prev_profile=""
        if [ -f "$active_profile_file" ]; then
          prev_profile="$(${cu}/tr -d '[:space:]' < "$active_profile_file")"
        fi

        if [ -z "''${DRY_RUN:-}" ]; then
          ${cu}/mkdir -p "$state_dir" "$dest_config"
          printf '%s\n' "$prev_profile" > "$prev_profile_file"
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

        has_effective_src() {
          local rel="$1" top
          top="''${rel%%/*}"
          if [ "$top" = "nvim" ]; then
            [ -d "$shared_root/nvim" ]
            return $?
          fi
          if [ "$profile" = "nixy" ] && [ -e "$nixy_root/$top" ]; then
            [ -e "$nixy_root/$rel" ]
            return $?
          fi
          [ -e "$shared_root/$rel" ]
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
            dst="$dest_config/$rel"
          fi
          if [ -L "$dst" ] || [ -f "$dst" ]; then
            $DRY_RUN_CMD ${cu}/rm -f "$dst"
            dst_parent="$(${cu}/dirname "$dst")"
            while [ "$dst_parent" != "$dest_config" ] && [ "$dst_parent" != "$HOME" ] && [ "$dst_parent" != "/" ]; do
              $DRY_RUN_CMD ${cu}/rmdir "$dst_parent" 2>/dev/null || break
              dst_parent="$(${cu}/dirname "$dst_parent")"
            done
          fi
        }

        if [ -f "$manifest_file" ]; then
          while IFS= read -r old_rel; do
            prune_rel "$old_rel"
          done < "$manifest_file"
        else
          if [ -d "$nixy_root" ]; then
            ${fu}/find "$nixy_root" -type f | ${cu}/sort | while IFS= read -r fb_file; do
              prune_rel "''${fb_file#"$nixy_root"/}"
            done
          fi
          if [ -d "$shared_root" ]; then
            ${fu}/find "$shared_root" -type f | ${cu}/sort | while IFS= read -r fb_file; do
              prune_rel "''${fb_file#"$shared_root"/}"
            done
          fi
        fi

        if [ -L "$dest_config/waybar/config" ]; then
          wtarget="$(${cu}/readlink "$dest_config/waybar/config" 2>/dev/null || true)"
          case "$wtarget" in
            /nix/store/*) $DRY_RUN_CMD ${cu}/rm -f "$dest_config/waybar/config" ;;
          esac
        fi

        tmp_manifest=""
        if [ -z "''${DRY_RUN:-}" ]; then
          tmp_manifest="$(${cu}/mktemp "$state_dir/.manifest.XXXXXX")"
        fi

        record_rel() {
          if [ -n "$tmp_manifest" ]; then
            printf '%s\n' "$1" >> "$tmp_manifest"
          fi
        }

        link_one() {
          local src="$1" dst="$2" rel="$3" dst_dir cur
          [ -f "$src" ] || return 0
          if [ -n "''${DRY_RUN:-}" ]; then
            $DRY_RUN_CMD ${cu}/ln -sfn "$src" "$dst"
            return 0
          fi
          dst_dir="$(${cu}/dirname "$dst")"
          cur="$dst_dir"
          while [ "$cur" != "$dest_config" ] && [ "$cur" != "$HOME" ] && [ "$cur" != "/" ]; do
            if [ -L "$cur" ]; then
              ${cu}/rm -f "$cur"
            fi
            cur="$(${cu}/dirname "$cur")"
          done
          ${cu}/mkdir -p "$dst_dir"
          if [ -d "$dst" ] && [ ! -L "$dst" ]; then
            ${cu}/rm -rf "$dst"
          fi
          ${cu}/ln -sfn "$src" "$dst"
          record_rel "$rel"
        }

        # 1. Symlink ~/.config/nvim -> /etc/nixos/config/nvim directly (preserving any local state files)
        if [ -d "$shared_root/nvim" ]; then
          if [ -d "$dest_config/nvim" ] && [ ! -L "$dest_config/nvim" ]; then
            if [ -z "''${DRY_RUN:-}" ]; then
              ${fu}/find "$dest_config/nvim" -type f | while IFS= read -r nvf; do
                nvrel="''${nvf#"$dest_config/nvim"/}"
                case "$nvrel" in
                  *.hm-bak|*.backup|*.swp|*~) continue ;;
                esac
                if [ ! -e "$shared_root/nvim/$nvrel" ]; then
                  ${cu}/mkdir -p "$(${cu}/dirname "$shared_root/nvim/$nvrel")"
                  ${cu}/cp -a "$nvf" "$shared_root/nvim/$nvrel"
                fi
              done
              ${cu}/rm -rf "$dest_config/nvim"
            fi
          fi
          $DRY_RUN_CMD ${cu}/ln -sfn "$shared_root/nvim" "$dest_config/nvim"
          record_rel "nvim"
        fi

        # 2. Symlink all other shared + profile-specific config entries
        if [ -d "$shared_root" ]; then
          {
            for e in "$shared_root"/*; do
              [ -e "$e" ] && ${cu}/basename "$e"
            done
            if [ "$profile" = "nixy" ] && [ -d "$nixy_root" ]; then
              for e in "$nixy_root"/*; do
                [ -e "$e" ] && ${cu}/basename "$e"
              done
            fi
          } | ${cu}/sort -u | while IFS= read -r app; do
            [ -n "$app" ] && [ "$app" != "nvim" ] || continue
            src_entry="$shared_root/$app"
            if [ "$profile" = "nixy" ] && [ -e "$nixy_root/$app" ]; then
              src_entry="$nixy_root/$app"
            fi
            if [ "$app" = "XCompose" ] && [ -f "$src_entry" ]; then
              link_one "$src_entry" "$HOME/.XCompose" "XCompose"
            elif [ -f "$src_entry" ]; then
              link_one "$src_entry" "$dest_config/$app" "$app"
            elif [ -d "$src_entry" ]; then
              if [ -L "$dest_config/$app" ]; then
                $DRY_RUN_CMD ${cu}/rm -f "$dest_config/$app"
              fi
              ${fu}/find "$src_entry" -type f | ${cu}/sort | while IFS= read -r f; do
                subrel="''${f#"$src_entry"/}"
                link_one "$f" "$dest_config/$app/$subrel" "$app/$subrel"
              done
            fi
          done
        fi

        if [ -n "$tmp_manifest" ]; then
          ${cu}/chmod 0644 "$tmp_manifest"
          ${cu}/mv -f "$tmp_manifest" "$manifest_file"
          printf '%s\n' "$profile" > "$active_profile_file"
        fi
      '';

  # Remove stale ~/.local/bin Omarchy/bar duplicates so they never shadow NixOS profile packages
  home.activation.omarchyCleanLocalBinShadows =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
      ]
      ''
        if [ -d "$HOME/.local/bin" ]; then
          for stale_bin in \
            "$HOME/.local/bin/quickshell-bar" \
            "$HOME/.local/bin/omarchy-ctl" \
            "$HOME/.local/bin/omarchy-menu" \
            "$HOME/.local/bin/omarchy-theme" \
            "$HOME/.local/bin/omarchy-wallpaper" \
            "$HOME/.local/bin/cycle-wallpaper" \
            "$HOME/.local/bin/set-theme" \
            "$HOME/.local/bin/swww" \
            "$HOME/.local/bin/swww-daemon" \
            "$HOME/.local/bin"/omarchy-*; do
            if [ -e "$stale_bin" ] || [ -L "$stale_bin" ]; then
              $DRY_RUN_CMD ${cu}/rm -f "$stale_bin"
            fi
          done
          if [ -L "$HOME/.local/bin/cava" ] && [ -x "${config.home.path}/bin/cava" ]; then
            $DRY_RUN_CMD ${cu}/rm -f "$HOME/.local/bin/cava"
          fi
        fi
        for stale_icon in \
          "$HOME/.local/share/icons/Maxy-Mono-Blue" \
          "$HOME/.local/share/icons/Maxy-Mono-Dark"; do
          if [ -L "$stale_icon" ]; then
            $DRY_RUN_CMD ${cu}/rm -f "$stale_icon"
          fi
        done
      '';

  # Ensure mutable runtime theme directories/files exist without touching user edits
  home.activation.omarchyBootstrapMutableTheme =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
        "omarchyDeployConfigs"
        "omarchyCleanLocalBinShadows"
      ]
      ''
        $DRY_RUN_CMD ${cu}/mkdir -p \
          "$HOME/.config/quickshell" \
          "$HOME/.cache/theme" \
          "$HOME/.config/current-theme" \
          "$HOME/.config/omarchy" \
          "$HOME/.config/btop/themes" \
          "$HOME/.config/kitty" \
          "$HOME/.config/foot" \
          "$HOME/.config/dunst/dunstrc.d"
        for t in \
          "$HOME/.config/quickshell/colors.json" \
          "$HOME/.config/current-theme/colors.json" \
          "$HOME/.config/current-theme/rofi.rasi" \
          "$HOME/.config/current-theme/hyprland.conf" \
          "$HOME/.config/current-theme/waybar.css" \
          "$HOME/.config/current-theme/kitty.conf" \
          "$HOME/.config/btop/themes/current.theme" \
          "$HOME/.config/btop/themes/omarchy.theme" \
          "$HOME/.config/kitty/current-theme.conf" \
          "$HOME/.config/foot/current-theme.ini" \
          "$HOME/.config/foot/omarchy-colors.ini"; do
          if [ -L "$t" ]; then
            $DRY_RUN_CMD ${cu}/rm -f "$t"
          fi
        done
        if [ ! -d "$HOME/.config/omarchy/current" ] || [ -L "$HOME/.config/omarchy/current" ]; then
          $DRY_RUN_CMD ${cu}/ln -sfn "../current-theme" "$HOME/.config/omarchy/current"
        fi
        if [ ! -L "$HOME/.cache/theme/colors.json" ] && [ ! -f "$HOME/.cache/theme/colors.json" ]; then
          $DRY_RUN_CMD ${cu}/ln -sfn "../../.config/current-theme/colors.json" "$HOME/.cache/theme/colors.json"
        fi
        if [ ! -f "$HOME/.config/quickshell/colors.json" ] || [ ! -f "$HOME/.config/current-theme/hyprland.conf" ] || [ ! -f "$HOME/.config/current-theme/waybar.css" ]; then
          export PATH="${config.home.path}/bin:/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin:$PATH:$HOME/.local/bin"
          $DRY_RUN_CMD omarchy-theme set --no-notify tokyo-night >/dev/null 2>&1 || true
        fi
      '';

  # Refresh dynamic theme outputs when switching profiles & reload active Wayland session daemons
  home.activation.omarchyActivateProfile =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
        "omarchyDeployConfigs"
        "omarchyCleanLocalBinShadows"
        "omarchyBootstrapMutableTheme"
      ]
      ''
        state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
        prev_profile=""
        if [ -f "$state_dir/.prev-profile" ]; then
          prev_profile="$(${cu}/tr -d '[:space:]' < "$state_dir/.prev-profile")"
        fi
        $DRY_RUN_CMD ${cu}/rm -f "$state_dir/.prev-profile"

        export PATH="${config.home.path}/bin:/etc/profiles/per-user/$USER/bin:/run/current-system/sw/bin:$PATH:$HOME/.local/bin"

        cur_slug=""
        if [ -f "$HOME/.config/current-theme/name" ]; then
          cur_slug="$(${cu}/tr -d '[:space:]' < "$HOME/.config/current-theme/name")"
        fi
        [ -n "$cur_slug" ] || cur_slug="tokyo-night"

        if [ "$prev_profile" != "${desktopProfile}" ] \
          || [ ! -f "$HOME/.config/dunst/dunstrc.d/99-omarchy-theme.conf" ] \
          || [ ! -f "$HOME/.config/rofi/omarchy-colors.rasi" ]; then
          $DRY_RUN_CMD omarchy-theme set --no-notify "$cur_slug" >/dev/null 2>&1 || true
        fi

        if [ -z "''${DRY_RUN:-}" ]; then
          uid_num="$(${cu}/id -u)"
          export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$uid_num}"
          if [ -z "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
            export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
          fi
          wayland_sock=""
          for ws in "$XDG_RUNTIME_DIR"/wayland-[0-9]*; do
            [ -S "$ws" ] || continue
            case "''${ws##*/}" in
              *.lock|*-awww-daemon*|*-swww*) continue ;;
              wayland-[0-9]*)
                wayland_sock="''${ws##*/}"
                break
                ;;
            esac
          done

          if [ -n "$wayland_sock" ]; then
            export WAYLAND_DISPLAY="$wayland_sock"
            ${pkgs.procps}/bin/pkill -u "$uid_num" -x '\.?rofi(-unwrapped|-wrapped)?' 2>/dev/null || true
            ${pkgs.procps}/bin/pkill -x dunst 2>/dev/null || true
            ${pkgs.procps}/bin/pkill -u "$uid_num" -x '\.?dunst(-wrapped)?' 2>/dev/null || true
            mpid="$(${pkgs.procps}/bin/pgrep -u "$uid_num" -x '\.?mango(-wrapped)?' | ${cu}/head -n 1 || true)"
            if [ -n "$mpid" ]; then
              if [ -z "''${MANGO_INSTANCE_SIGNATURE:-}" ]; then
                if [ -S "$XDG_RUNTIME_DIR/mango-$mpid.sock" ]; then
                  export MANGO_INSTANCE_SIGNATURE="$XDG_RUNTIME_DIR/mango-$mpid.sock"
                else
                  for ms in "$XDG_RUNTIME_DIR"/mango-*.sock; do
                    [ -S "$ms" ] || continue
                    export MANGO_INSTANCE_SIGNATURE="$ms"
                    break
                  done
                fi
              fi
              mmsg dispatch reload_config >/dev/null 2>&1 || true
            fi
            if [ -d "$XDG_RUNTIME_DIR/hypr" ]; then
              for hs in "$XDG_RUNTIME_DIR/hypr"/*; do
                [ -S "$hs/.socket.sock" ] || continue
                hpid="$(${cu}/head -n 1 "$hs/hyprland.lock" 2>/dev/null || true)"
                if [ -n "$hpid" ] && kill -0 "$hpid" 2>/dev/null; then
                  export HYPRLAND_INSTANCE_SIGNATURE="''${hs##*/}"
                  hyprctl reload >/dev/null 2>&1 || true
                  break
                fi
              done
            fi
            quickshell-bar restart >/dev/null 2>&1 || true
          fi
        fi
      '';
}
