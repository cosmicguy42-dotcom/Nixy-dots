# ==============================================================================
# Module: modules/wallpaper.nix
# Image-only horizontal filmstrip wallpaper switcher (`Super+W` / `Super+Shift+W`),
# `swww`/`swww-daemon` compatibility shims for `pkgs.awww`, `480x270` cached
# thumbnails in `~/.cache/wallpaper-thumbs/`, `omarchy-wallpaper`, and
# `cycle-wallpaper` (`Super+Ctrl+Space` -> `swww img --transition-type fade
# --transition-duration 0.4` + `~/.cache/current-wallpaper` + `matugen`).
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  swwwShimPkg = pkgs.writeShellApplication {
    name = "swww";
    runtimeInputs = [ pkgs.awww ];
    text = ''
      exec awww "$@"
    '';
  };

  swwwDaemonShimPkg = pkgs.writeShellApplication {
    name = "swww-daemon";
    runtimeInputs = [ pkgs.awww ];
    text = ''
      exec awww-daemon "$@"
    '';
  };

  omarchyWallpaperPkg = pkgs.writeShellApplication {
    name = "omarchy-wallpaper";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      jq
      file
      procps
      imagemagick
      ffmpeg
      awww
      swwwShimPkg
      swwwDaemonShimPkg
      feh
      rofi
      quickshell
      libnotify
    ];
    text = builtins.readFile ./wallpaper/omarchy-wallpaper.sh;
  };

  cycleWallpaperPkg = pkgs.writeShellApplication {
    name = "cycle-wallpaper";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnused
      awww
      swwwShimPkg
      swwwDaemonShimPkg
      feh
      libnotify
    ];
    text = builtins.readFile ./wallpaper/cycle-wallpaper.sh;
  };

  wallpaperPickerAliasPkg = pkgs.writeShellApplication {
    name = "omarchy-wallpaper-picker";
    runtimeInputs = [ omarchyWallpaperPkg ];
    text = ''
      exec omarchy-wallpaper menu "$@"
    '';
  };
in
{
  home.packages = [
    pkgs.awww
    pkgs.imagemagick
    pkgs.ffmpeg
    swwwShimPkg
    swwwDaemonShimPkg
    omarchyWallpaperPkg
    cycleWallpaperPkg
    wallpaperPickerAliasPkg
  ];

  xdg.configFile = {
    "omarchy/wallpaper-picker/shell.qml".source = ./wallpaper/shell.qml;
    "rofi/omarchy-wallpaper.rasi".source = ./wallpaper/omarchy-wallpaper.rasi;
  };

  # Ensure writable thumbnail cache & current-wallpaper state exist on fresh machines
  home.activation.omarchyBootstrapWallpaper = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p \
      "$HOME/.cache/wallpaper-thumbs" \
      "$HOME/Pictures/Wallpapers" \
      "$HOME/Pictures/wallpaper"

    if [ ! -f "$HOME/.cache/current-wallpaper" ]; then
      first_wall="$(${pkgs.findutils}/bin/find "$HOME/Pictures/wallpaper" "$HOME/Pictures/Wallpapers" -maxdepth 2 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) 2>/dev/null | ${pkgs.coreutils}/bin/sort | ${pkgs.coreutils}/bin/head -n 1 || true)"
      if [ -n "$first_wall" ] && [ -f "$first_wall" ]; then
        printf '%s\n' "$first_wall" > "$HOME/.cache/current-wallpaper"
      fi
    fi
  '';
}
