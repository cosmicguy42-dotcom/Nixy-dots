# ==============================================================================
# Module: rofi.nix
# Builds ShellCheck-verified Omarchy desktop scripts; Rofi themes live in ../config/rofi/
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  runtimeDeps = with pkgs; [
    bash
    coreutils
    findutils
    gnugrep
    gnused
    gawk
    jq
    file
    procps
    util-linux
    systemd
    curl
    rofi
    rofimoji
    quickshell
    waybar
    kitty
    dunst
    libnotify
    glib
    fontconfig
    awww
    feh
    imagemagick
    ffmpeg
    matugen
    wl-clipboard
    cliphist
    grim
    slurp
    satty
    wf-recorder
    hyprpicker
    hyprlock
    hyprsunset
    brightnessctl
    pamixer
    pulseaudio
    tesseract
    zbar
    qrencode
    fastfetch
    wlr-randr
  ];

  ctlLinks = [
    "swww"
    "swww-daemon"
    "set-theme"
    "cycle-wallpaper"
    "omarchy-wallpaper-picker"
    "omarchy-matugen"
    "omarchy-osd"
    "omarchy-audio-volume"
    "omarchy-audio-switch"
    "omarchy-brightness"
    "omarchy-toggle-idle"
    "omarchy-toggle-nightlight"
    "omarchy-toggle-dnd"
    "omarchy-toggle-gaps"
    "omarchy-window-pop"
    "omarchy-bar-toggle"
    "omarchy-font"
    "omarchy-powerprofile"
    "omarchy-monitor-scale"
    "omarchy-screenshot"
    "omarchy-screenrecord"
    "omarchy-ocr"
    "omarchy-qr"
    "omarchy-clipboard"
    "omarchy-emoji"
    "omarchy-keybinds"
    "omarchy-launch-or-focus"
    "omarchy-cmd-terminal-cwd"
    "omarchy-webapp"
    "omarchy-nixos"
    "omarchy-about"
    "omarchy-lock"
  ];

  omarchyScriptsPkg =
    pkgs.runCommand "omarchy-scripts"
      {
        nativeBuildInputs = with pkgs; [
          shellcheck
        ];
      }
      ''
        mkdir -p "$out/bin"
        ws() {
          printf '#!${pkgs.bash}/bin/bash\nset -euo pipefail\nexport PATH="$HOME/.local/bin:%s:${lib.makeBinPath runtimeDeps}:$PATH"\n' "$out/bin" > "$out/bin/$1"
          cat "$2" >> "$out/bin/$1"
          chmod 0755 "$out/bin/$1"
          shellcheck -s bash "$out/bin/$1"
        }
        ws omarchy-ctl ${../scripts/omarchy-ctl.sh}
        ws omarchy-menu ${../scripts/omarchy-menu.sh}
        ws omarchy-theme ${../scripts/omarchy-theme.sh}
        ws omarchy-wallpaper ${../scripts/omarchy-wallpaper.sh}
        for l in ${lib.concatStringsSep " " ctlLinks}; do
          ln -s omarchy-ctl "$out/bin/$l"
        done
      '';
in
{
  home.packages = [
    omarchyScriptsPkg
  ];
}
