# ==============================================================================
# Module: modules/rofi.nix
# Compact 0px Wayland Rofi (`300px × 6 lines` Control Hub, `340px` App Launcher),
# plus the complete 25-script Omarchy OSD, Toggle, Capture, Power, Scale, WebApp,
# and NixOS system control suite. Zero hardcoded user paths.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  commonOmarchyInputs = with pkgs; [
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
    kitty
    dunst
    libnotify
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

  omarchyScriptNames = [
    "omarchy-osd"
    "omarchy-audio-volume"
    "omarchy-audio-switch"
    "omarchy-brightness"
    "omarchy-toggle-idle"
    "omarchy-toggle-nightlight"
    "omarchy-toggle-dnd"
    "omarchy-toggle-gaps"
    "omarchy-window-pop"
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
    "omarchy-menu"
  ];

  omarchyScriptPkgs = map (
    name:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = commonOmarchyInputs;
      text = builtins.readFile (./rofi + "/${name}.sh");
    }
  ) omarchyScriptNames;
in
{
  programs.rofi = {
    enable = true;
    package = pkgs.rofi;
  };

  home.packages = [ pkgs.rofimoji ] ++ omarchyScriptPkgs;

  xdg.configFile = {
    "rofi/config.rasi".text = ''
      configuration {
          modi:                       "drun,run,filebrowser,window";
          show-icons:                 true;
          display-drun:               "";
          display-run:                "󰆍";
          display-filebrowser:        "󰉋";
          display-window:             "󰖯";
          drun-display-format:        "{name}";
          window-format:              "{w} · {c} · {t}";
          font:                       "JetBrainsMono Nerd Font 10.5";
          icon-theme:                 "Papirus-Dark";
          disable-history:            false;
          click-to-exit:              true;
          drun-use-desktop-cache:     false;
      }

      @import "~/.config/current-theme/rofi.rasi"

      * {
          font:                       "JetBrainsMono Nerd Font 10.5";
          background-color:           transparent;
          text-color:                 @fg;
      }

      window {
          transparency:               "real";
          location:                   center;
          anchor:                     center;
          width:                      340px;
          border:                     2px solid;
          border-color:               @accent;
          border-radius:              0px;
          background-color:           @bg;
      }

      mainbox {
          spacing:                    6px;
          padding:                    8px;
          orientation:                vertical;
          children:                   [ "inputbar", "listview" ];
      }

      inputbar {
          spacing:                    8px;
          padding:                    5px 8px;
          border-radius:              0px;
          background-color:           @bg-alt;
          border:                     1px solid;
          border-color:               @border-col;
          text-color:                 @fg;
          children:                   [ "prompt", "entry" ];
      }

      prompt {
          background-color:           transparent;
          text-color:                 @accent;
          font:                       "JetBrainsMono Nerd Font Bold 10.5";
      }

      entry {
          background-color:           transparent;
          text-color:                 @fg;
          cursor:                     text;
          placeholder:                "Launch...";
          placeholder-color:          @fg-muted;
      }

      listview {
          columns:                    1;
          lines:                      6;
          cycle:                      true;
          dynamic:                    true;
          scrollbar:                  false;
          layout:                     vertical;
          fixed-height:               true;
          fixed-columns:              true;
          spacing:                    2px;
          padding:                    2px 0px 0px 0px;
      }

      element {
          spacing:                    8px;
          padding:                    5px 8px;
          border-radius:              0px;
          background-color:           transparent;
          text-color:                 @fg;
          orientation:                horizontal;
      }

      element selected.normal {
          background-color:           @accent;
          text-color:                 @selected-fg;
          border:                     0px;
      }

      element-icon {
          size:                       18px;
      }

      element-text {
          text-color:                 inherit;
          vertical-align:             0.5;
      }
    '';

    "rofi/omarchy-hub.rasi".text = ''
      @import "~/.config/current-theme/rofi.rasi"

      configuration {
          show-icons: false;
      }

      * {
          font:                       "JetBrainsMono Nerd Font 10.5";
          background-color:           transparent;
          text-color:                 @fg;
      }

      window {
          transparency:               "real";
          location:                   center;
          anchor:                     center;
          width:                      300px;
          border:                     2px solid;
          border-color:               @accent;
          border-radius:              0px;
          background-color:           @bg;
      }

      mainbox {
          spacing:                    8px;
          padding:                    10px;
          orientation:                vertical;
          children:                   [ "inputbar", "listview" ];
      }

      inputbar {
          spacing:                    8px;
          padding:                    5px 8px;
          border-radius:              0px;
          background-color:           @bg-alt;
          border:                     1px solid;
          border-color:               @border-col;
          text-color:                 @fg;
          children:                   [ "prompt", "entry" ];
      }

      prompt {
          text-color:                 @accent;
          font:                       "JetBrainsMono Nerd Font Bold 10.5";
      }

      entry {
          text-color:                 @fg;
          placeholder:                "Filter...";
          placeholder-color:          @fg-muted;
      }

      listview {
          columns:                    1;
          lines:                      6;
          cycle:                      true;
          dynamic:                    true;
          scrollbar:                  false;
          layout:                     vertical;
          fixed-height:               false;
          fixed-columns:              true;
          spacing:                    2px;
          padding:                    2px 0px 0px 0px;
      }

      element {
          spacing:                    8px;
          padding:                    6px 10px;
          border-radius:              0px;
          background-color:           transparent;
          text-color:                 @fg;
          cursor:                     pointer;
          orientation:                horizontal;
      }

      element normal.normal,
      element alternate.normal {
          background-color:           transparent;
          text-color:                 @fg;
      }

      element selected.normal,
      element selected.active {
          background-color:           @accent;
          text-color:                 @selected-fg;
          border:                     0px;
      }

      element-text {
          background-color:           transparent;
          text-color:                 inherit;
          cursor:                     inherit;
          vertical-align:             0.5;
          horizontal-align:           0.0;
      }
    '';

    "rofi/omarchy-menu.rasi".text = ''
      @import "~/.config/current-theme/rofi.rasi"

      configuration {
          show-icons: false;
      }

      * {
          font: "JetBrainsMono Nerd Font 10.5";
          background-color: transparent;
          text-color: @fg;
      }

      window {
          location: center;
          anchor: center;
          width: 300px;
          border: 2px solid;
          border-color: @accent;
          border-radius: 0px;
          background-color: @bg;
      }

      mainbox {
          spacing: 6px;
          padding: 8px;
          children: [ "inputbar", "listview" ];
      }

      inputbar {
          spacing: 8px;
          padding: 5px 8px;
          border: 1px solid;
          border-color: @border-col;
          border-radius: 0px;
          background-color: @bg-alt;
          children: [ "prompt", "entry" ];
      }

      prompt {
          text-color: @accent;
          font: "JetBrainsMono Nerd Font Bold 10.5";
      }

      entry {
          placeholder: "Filter...";
          placeholder-color: @fg-muted;
          text-color: @fg;
      }

      listview {
          columns: 1;
          lines: 6;
          spacing: 2px;
          cycle: true;
          dynamic: true;
          scrollbar: false;
          fixed-height: false;
      }

      element {
          padding: 5px 8px;
          spacing: 8px;
          border-radius: 0px;
          text-color: @fg;
      }

      element selected.normal {
          background-color: @accent;
          text-color: @selected-fg;
      }

      element-text {
          text-color: inherit;
      }
    '';

    "rofi/omarchy-theme.rasi".text = ''
      @import "~/.config/current-theme/rofi.rasi"

      * {
          font: "JetBrainsMono Nerd Font 10.5";
          background-color: transparent;
          text-color: @fg;
      }

      window {
          transparency: "real";
          location: center;
          anchor: center;
          width: 300px;
          border: 2px solid;
          border-color: @accent;
          border-radius: 0px;
          background-color: @bg;
      }

      mainbox {
          spacing: 6px;
          padding: 8px;
          children: [ "inputbar", "listview" ];
      }

      inputbar {
          spacing: 8px;
          padding: 5px 8px;
          border: 1px solid;
          border-color: @border-col;
          border-radius: 0px;
          background-color: @bg-alt;
          children: [ "prompt", "entry" ];
      }

      prompt {
          text-color: @accent;
          font: "JetBrainsMono Nerd Font Bold 10.5";
      }

      entry {
          placeholder: "Select theme...";
          placeholder-color: @fg-muted;
          text-color: @fg;
      }

      listview {
          columns: 1;
          lines: 6;
          spacing: 2px;
          cycle: true;
          dynamic: true;
          scrollbar: false;
          fixed-height: false;
          fixed-columns: true;
      }

      element {
          spacing: 6px;
          padding: 5px 8px;
          border-radius: 0px;
          text-color: @fg;
      }

      element normal.active,
      element alternate.active {
          background-color: @surface;
          text-color: @accent;
          border: 0px 0px 0px 2px;
          border-color: @accent;
      }

      element selected.normal,
      element selected.active {
          background-color: @accent;
          text-color: @selected-fg;
      }

      element-text {
          text-color: inherit;
          vertical-align: 0.5;
      }
    '';

    "rofi/power-theme.rasi".text = ''
      @import "~/.config/current-theme/rofi.rasi"

      * {
          background-color: transparent;
          text-color: @fg;
          font: "JetBrainsMono Nerd Font 10.5";
      }

      window {
          background-color: @bg;
          border: 2px solid;
          border-color: @accent;
          border-radius: 0px;
          width: 240px;
          padding: 8px;
          location: center;
      }

      mainbox {
          children: [ inputbar, listview ];
          spacing: 6px;
      }

      inputbar {
          children: [ prompt ];
          background-color: @bg-alt;
          padding: 5px 8px;
          border: 1px solid;
          border-color: @border-col;
          border-radius: 0px;
      }

      prompt {
          text-color: @accent;
          font: "JetBrainsMono Nerd Font Bold 10.5";
      }

      listview {
          lines: 5;
          spacing: 2px;
          scrollbar: false;
      }

      element {
          padding: 5px 8px;
          border-radius: 0px;
      }

      element selected.normal {
          background-color: @accent;
          text-color: @selected-fg;
      }

      element-text {
          text-color: inherit;
      }
    '';

    "rofi/powermenu.sh" = {
      executable = true;
      text = ''
        #!/usr/bin/env bash
        if pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?'; then
          exit 0
        fi
        LOCK="  Lock"
        LOGOUT="󰍃  Logout"
        SUSPEND="󰒲  Suspend"
        REBOOT="󰑓  Reboot"
        SHUTDOWN="󰐥  Shutdown"
        chosen="$(printf '%s\n' "$LOCK" "$LOGOUT" "$SUSPEND" "$REBOOT" "$SHUTDOWN" | rofi -dmenu -i -theme "$HOME/.config/rofi/power-theme.rasi" -p " Session")" || exit 0
        case "$chosen" in
          "$LOCK") omarchy-lock ;;
          "$LOGOUT")
            if pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
              mmsg dispatch quit
            elif [ -n "''${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
              hyprctl dispatch exit
            else
              loginctl terminate-user "''${USER:-$(id -un)}"
            fi
            ;;
          "$SUSPEND") systemctl suspend ;;
          "$REBOOT") systemctl reboot ;;
          "$SHUTDOWN") systemctl poweroff ;;
        esac
      '';
    };

    "rofi/omarchy-wide.rasi".text = ''
      @import "~/.config/current-theme/rofi.rasi"

      configuration {
          show-icons: false;
      }

      * {
          font: "JetBrainsMono Nerd Font 10";
          background-color: transparent;
          text-color: @fg;
      }

      window {
          location: center;
          anchor: center;
          width: 460px;
          border: 2px solid;
          border-color: @accent;
          border-radius: 0px;
          background-color: @bg;
      }

      mainbox {
          spacing: 6px;
          padding: 8px;
          children: [ "inputbar", "listview" ];
      }

      inputbar {
          spacing: 8px;
          padding: 5px 8px;
          border: 1px solid;
          border-color: @border-col;
          border-radius: 0px;
          background-color: @bg-alt;
          children: [ "prompt", "entry" ];
      }

      prompt {
          text-color: @accent;
          font: "JetBrainsMono Nerd Font Bold 10.5";
      }

      entry {
          placeholder: "Search...";
          placeholder-color: @fg-muted;
          text-color: @fg;
      }

      listview {
          columns: 1;
          lines: 10;
          spacing: 2px;
          cycle: true;
          dynamic: true;
          scrollbar: false;
      }

      element {
          padding: 5px 8px;
          border-radius: 0px;
          text-color: @fg;
      }

      element selected.normal {
          background-color: @accent;
          text-color: @selected-fg;
      }

      element-text {
          text-color: inherit;
      }
    '';
  };
}
