# ==============================================================================
# Module: wallpaper.nix
# Bootstraps wallpaper directories & cache; picker UI lives in ../config/omarchy/wallpaper-picker/
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

{
  home.activation.omarchyBootstrapWallpaper =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
        "omarchyDeployConfigs"
      ]
      ''
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.cache/wallpaper-thumbs" "$HOME/Pictures/Wallpapers" "$HOME/Pictures/wallpaper"
        if [ ! -f "$HOME/.cache/current-wallpaper" ]; then
          w="$(${pkgs.findutils}/bin/find "$HOME/Pictures/wallpaper" "$HOME/Pictures/Wallpapers" -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | ${pkgs.coreutils}/bin/sort | ${pkgs.coreutils}/bin/head -n 1 || true)"
          [ -n "$w" ] && [ -f "$w" ] && printf '%s\n' "$w" > "$HOME/.cache/current-wallpaper"
        fi
      '';
}
