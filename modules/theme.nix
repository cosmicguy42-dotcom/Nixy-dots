# ==============================================================================
# Module: theme.nix
# Deploys ../config/* as writable files into ~/.config/* & bootstraps mutable theme state
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  configSrc = ../config;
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
        $DRY_RUN_CMD ${pkgs.findutils}/bin/find "$HOME/.config" "$HOME/.local/share" "$HOME/.icons" -maxdepth 4 -name '*.hm-bak' -delete 2>/dev/null || true
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$HOME"/*.hm-bak "$HOME"/.*.hm-bak 2>/dev/null || true
      '';

  # Reproducibly deploy 100% of /etc/nixos/config/* into $HOME/.config/* as writable files
  home.activation.omarchyDeployConfigs =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
      ]
      ''
        if [ -L "$HOME/.config/waybar/config" ]; then
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$HOME/.config/waybar/config"
        fi
        ${pkgs.findutils}/bin/find "${configSrc}" -type f | while IFS= read -r src; do
          rel="''${src#${configSrc}/}"
          if [ "$rel" = "XCompose" ]; then
            dst="$HOME/.XCompose"
          else
            dst="$HOME/.config/$rel"
          fi
          dst_dir="$(${pkgs.coreutils}/bin/dirname "$dst")"
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$dst_dir"
          if [ -L "$dst" ]; then
            $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$dst"
          fi
          if [ -x "$src" ]; then
            $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -m 0755 "$src" "$dst"
          else
            $DRY_RUN_CMD ${pkgs.coreutils}/bin/install -m 0644 "$src" "$dst"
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
      ]
      ''
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p \
          "$HOME/.config/quickshell" \
          "$HOME/.cache/theme" \
          "$HOME/.config/current-theme" \
          "$HOME/.config/omarchy" \
          "$HOME/.config/btop/themes" \
          "$HOME/.config/kitty" \
          "$HOME/.config/foot"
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
          "$HOME/.config/foot/current-theme.ini"; do
          if [ -L "$t" ]; then
            $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$t"
          fi
        done
        if [ ! -d "$HOME/.config/omarchy/current" ] || [ -L "$HOME/.config/omarchy/current" ]; then
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "../current-theme" "$HOME/.config/omarchy/current"
        fi
        if [ ! -L "$HOME/.cache/theme/colors.json" ] && [ ! -f "$HOME/.cache/theme/colors.json" ]; then
          $DRY_RUN_CMD ${pkgs.coreutils}/bin/ln -sfn "../../.config/current-theme/colors.json" "$HOME/.cache/theme/colors.json"
        fi
        if [ ! -f "$HOME/.config/quickshell/colors.json" ] || [ ! -f "$HOME/.config/current-theme/hyprland.conf" ] || [ ! -f "$HOME/.config/current-theme/waybar.css" ]; then
          export PATH="$HOME/.local/bin:/etc/profiles/per-user/$USER/bin:$PATH"
          $DRY_RUN_CMD omarchy-theme set --no-notify tokyo-night >/dev/null 2>&1 || true
        fi
      '';
}
