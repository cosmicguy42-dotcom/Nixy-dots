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
        ws omarchy-ctl ${./rofi/omarchy-ctl.sh}
        ws omarchy-menu ${./rofi/omarchy-menu.sh}
        ws omarchy-theme ${./theme/omarchy-theme.sh}
        ws omarchy-wallpaper ${./wallpaper/omarchy-wallpaper.sh}
        for l in ${lib.concatStringsSep " " ctlLinks}; do
          ln -s omarchy-ctl "$out/bin/$l"
        done
      '';

  hubRasi =
    w: ph:
    "@import \"~/.config/current-theme/rofi.rasi\"\nconfiguration { show-icons: false; }\n* { font: \"JetBrainsMono Nerd Font 10\"; background-color: transparent; text-color: @fg; }\nwindow { transparency: \"real\"; location: center; anchor: center; width: ${w}; border: 2px solid; border-color: @accent; border-radius: 0px; background-color: @bg; }\nmainbox { spacing: 6px; padding: 8px; orientation: vertical; children: [ \"inputbar\", \"listview\" ]; }\ninputbar { spacing: 6px; padding: 4px 8px; border-radius: 0px; background-color: @bg-alt; border: 1px solid; border-color: @border-col; text-color: @fg; children: [ \"prompt\", \"entry\" ]; }\nprompt { text-color: @accent; font: \"JetBrainsMono Nerd Font Bold 10\"; }\nentry { text-color: @fg; placeholder: \"${ph}\"; placeholder-color: @fg-muted; }\nlistview { columns: 1; lines: 10; cycle: true; dynamic: true; scrollbar: false; layout: vertical; fixed-height: false; fixed-columns: true; spacing: 2px; padding: 2px 0px 0px 0px; }\nelement { spacing: 6px; padding: 5px 8px; border-radius: 0px; background-color: transparent; text-color: @fg; cursor: pointer; orientation: horizontal; }\nelement normal.normal, element alternate.normal { background-color: transparent; text-color: @fg; }\nelement normal.active, element alternate.active { background-color: @surface; text-color: @accent; border: 0px 0px 0px 2px; border-color: @accent; }\nelement selected.normal, element selected.active { background-color: @accent; text-color: @selected-fg; border: 0px; }\nelement-text { background-color: transparent; text-color: inherit; vertical-align: 0.5; horizontal-align: 0.0; }\n";
in
{
  programs.rofi = {
    enable = true;
    package = pkgs.rofi;
  };

  home.packages = [
    omarchyScriptsPkg
  ];

  xdg.configFile = {
    "rofi/config.rasi".text = hubRasi "240px" "Search...";
    "rofi/omarchy-hub.rasi".text = hubRasi "230px" "Filter...";
    "rofi/omarchy-menu.rasi".text = hubRasi "230px" "Filter...";
    "rofi/omarchy-theme.rasi".text = hubRasi "230px" "Theme...";
    "rofi/power-theme.rasi".text = "@import \"~/.config/current-theme/rofi.rasi\"\n* { background-color: transparent; text-color: @fg; font: \"JetBrainsMono Nerd Font 10.5\"; }\nwindow { background-color: @bg; border: 2px solid; border-color: @accent; border-radius: 0px; width: 240px; padding: 8px; location: center; }\nmainbox { children: [ inputbar, listview ]; spacing: 6px; }\ninputbar { children: [ prompt ]; background-color: @bg-alt; padding: 5px 8px; border: 1px solid; border-color: @border-col; border-radius: 0px; }\nprompt { text-color: @accent; font: \"JetBrainsMono Nerd Font Bold 10.5\"; }\nlistview { lines: 5; spacing: 2px; scrollbar: false; }\nelement { padding: 5px 8px; border-radius: 0px; }\nelement selected.normal { background-color: @accent; text-color: @selected-fg; }\nelement-text { text-color: inherit; }\n";
    "rofi/powermenu.sh" = {
      executable = true;
      text = "#!/usr/bin/env bash\npkill -u \"$(id -u)\" -x '\\.?rofi(-unwrapped|-wrapped)?' && exit 0\nchosen=\"$(printf '%s\\n' \"  Lock\" \"󰍃  Logout\" \"󰒲  Suspend\" \"󰑓  Reboot\" \"󰐥  Shutdown\" | rofi -dmenu -i -theme \"$HOME/.config/rofi/power-theme.rasi\" -p \" Session\")\" || exit 0\ncase \"$chosen\" in *\"Lock\") omarchy-lock ;; *\"Suspend\") systemctl suspend ;; *\"Reboot\") systemctl reboot ;; *\"Shutdown\") systemctl poweroff ;; *\"Logout\") if pgrep -u \"$(id -u)\" -x '\\.?mango(-wrapped)?' >/dev/null 2>&1; then mmsg dispatch quit; elif [ -n \"\${HYPRLAND_INSTANCE_SIGNATURE:-}\" ]; then hyprctl dispatch exit; else loginctl terminate-user \"\${USER:-$(id -un)}\"; fi ;; esac\n";
    };
  };
}
