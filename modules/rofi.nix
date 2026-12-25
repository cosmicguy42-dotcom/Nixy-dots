# ==============================================================================
# Module: modules/rofi.nix
# Compact 0px Wayland Rofi (`300px` Control Hub, `340px` App Launcher), nested
# `omarchy-menu` (`Apps / Style / Capture / Setup / System` + flat fuzzy actions),
# `omarchy-emoji`, `omarchy-clipboard`, `omarchy-keybinds`, `omarchy-screenshot`,
# and `omarchy-screenrecord`. Zero hardcoded user paths.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  omarchyScreenshotPkg = pkgs.writeShellApplication {
    name = "omarchy-screenshot";
    runtimeInputs = with pkgs; [
      coreutils
      grim
      slurp
      satty
      wl-clipboard
      libnotify
    ];
    text = ''
      SAVE_DIR="$HOME/Pictures/Screenshots"
      mkdir -p "$SAVE_DIR"
      ts="$(date +%Y%m%d-%H%M%S)"
      mode="''${1:-region}"

      case "$mode" in
        region)
          geom="$(slurp 2>/dev/null)" || exit 0
          [ -n "$geom" ] || exit 0
          out="$SAVE_DIR/satty-$ts.png"
          grim -g "$geom" - | satty \
            --filename - \
            --output-filename "$out" \
            --early-exit \
            --copy-command "wl-copy"
          ;;
        full|fullscreen)
          out="$SAVE_DIR/screenshot-$ts.png"
          grim "$out"
          wl-copy < "$out"
          notify-send -u low -t 2500 -i "$out" "Screenshot Saved" "$out (copied to clipboard)" >/dev/null 2>&1 || true
          ;;
        *)
          echo "Usage: omarchy-screenshot [region|full]" >&2
          exit 1
          ;;
      esac
    '';
  };

  omarchyScreenrecordPkg = pkgs.writeShellApplication {
    name = "omarchy-screenrecord";
    runtimeInputs = with pkgs; [
      coreutils
      procps
      slurp
      wf-recorder
      wl-clipboard
      libnotify
    ];
    text = ''
      REC_DIR="$HOME/Videos/Recordings"
      STATE_FILE="''${XDG_RUNTIME_DIR:-/tmp}/omarchy-recording-path"
      mkdir -p "$REC_DIR"

      if pgrep -u "$(id -u)" -x wf-recorder >/dev/null 2>&1; then
        pkill -INT -u "$(id -u)" -x wf-recorder || true
        sleep 0.3
        pkill -RTMIN+8 -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true
        saved=""
        [ -f "$STATE_FILE" ] && saved="$(cat "$STATE_FILE")"
        rm -f "$STATE_FILE"
        if [ -n "$saved" ] && [ -f "$saved" ]; then
          printf '%s' "$saved" | wl-copy || true
          notify-send -u normal -t 3500 "Screen Recording Saved" "$saved" >/dev/null 2>&1 || true
        else
          notify-send -u low -t 2500 "Screen Recording" "Stopped recording" >/dev/null 2>&1 || true
        fi
        exit 0
      fi

      geom="$(slurp 2>/dev/null)" || exit 0
      [ -n "$geom" ] || exit 0

      out="$REC_DIR/recording-$(date +%Y%m%d-%H%M%S).mp4"
      printf '%s\n' "$out" > "$STATE_FILE"
      nohup wf-recorder -g "$geom" -f "$out" >/dev/null 2>&1 &
      sleep 0.2
      pkill -RTMIN+8 -u "$(id -u)" -x '\.?waybar(-wrapped)?' 2>/dev/null || true
      notify-send -u low -t 2200 "Screen Recording Started" "Press Alt+Print again to stop" >/dev/null 2>&1 || true
    '';
  };

  omarchyEmojiPkg = pkgs.writeShellApplication {
    name = "omarchy-emoji";
    runtimeInputs = with pkgs; [
      procps
      rofi
      rofimoji
      wl-clipboard
    ];
    text = ''
      if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true
        exit 0
      fi

      theme_args=""
      if [ -f "$HOME/.config/rofi/omarchy-wide.rasi" ]; then
        theme_args="-theme $HOME/.config/rofi/omarchy-wide.rasi"
      fi

      exec rofimoji \
        --action copy \
        --clipboarder wl-copy \
        --selector rofi \
        --selector-args "$theme_args -i"
    '';
  };

  omarchyClipboardPkg = pkgs.writeShellApplication {
    name = "omarchy-clipboard";
    runtimeInputs = with pkgs; [
      coreutils
      procps
      rofi
      cliphist
      wl-clipboard
      libnotify
    ];
    text = ''
      if [ "''${1:-}" = "--wipe" ]; then
        cliphist wipe
        notify-send -u low -t 2000 "Clipboard" "Cleared clipboard history" >/dev/null 2>&1 || true
        exit 0
      fi

      if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true
        exit 0
      fi

      rasi_args=()
      if [ -f "$HOME/.config/rofi/omarchy-wide.rasi" ]; then
        rasi_args=(-theme "$HOME/.config/rofi/omarchy-wide.rasi")
      fi

      selection="$(cliphist list | rofi -dmenu -i -p "󰅌 Clipboard" "''${rasi_args[@]}")" || exit 0
      [ -n "$selection" ] || exit 0
      printf '%s' "$selection" | cliphist decode | wl-copy
    '';
  };

  omarchyKeybindsPkg = pkgs.writeShellApplication {
    name = "omarchy-keybinds";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
      gawk
      procps
      rofi
    ];
    text = ''
      if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true
        exit 0
      fi

      rasi_args=()
      if [ -f "$HOME/.config/rofi/omarchy-hub.rasi" ]; then
        rasi_args=(-theme "$HOME/.config/rofi/omarchy-hub.rasi")
      elif [ -f "$HOME/.config/rofi/omarchy-menu.rasi" ]; then
        rasi_args=(-theme "$HOME/.config/rofi/omarchy-menu.rasi")
      fi
      rasi_args+=(-theme-str 'window { width: 460px; } listview { lines: 10; }')

      build_cheatsheet() {
        cat <<'EOF'
      Super + Return         │ Terminal (Kitty)
      Super + Space          │ Control Menu
      Super + R              │ App Launcher (drun)
      Super + Ctrl + Space   │ Cycle Wallpaper
      Super + Shift + W      │ Filmstrip Wallpapers
      Super + Shift + T      │ Theme Switcher
      Super + Ctrl + E       │ Emoji Picker
      Super + Ctrl + V       │ Clipboard History
      Ctrl + Alt + K         │ Keybinds Cheatsheet
      Super + W / Super + Q  │ Close Window
      Super + F              │ Toggle Floating
      Super + Shift + F      │ Toggle Fullscreen
      Super + E              │ File Manager (PCManFM-Qt)
      Super + Y              │ Terminal Files (Yazi)
      Super + B              │ Web Browser (LibreWolf)
      Super + N              │ Neovim (LazyVim)
      Super + T              │ Activity Monitor (btop)
      Super + L              │ Lock Screen
      Super + 1..9, 0        │ Workspace 1..10
      Super + Shift + 1..9,0 │ Move to Workspace 1..10
      Super + Arrows         │ Focus Window
      Super + Shift + Arrows │ Move Window
      Super + S / Shift + S  │ Scratchpad Toggle / Send
      Super + LMB / RMB      │ Move / Resize Window
      Print / Shift + Print  │ Region / Full Screenshot
      Alt + Print            │ Toggle Screen Record
      Alt + Shift            │ Switch Layout (US/FR)
      EOF

        if [ -f "$HOME/.config/mango/config.conf" ] && pgrep -u "$(id -u)" -x '\.?mango(-wrapped)?' >/dev/null 2>&1; then
          printf '\n── Active MangoWC Binds ──\n'
          grep -E '^bind[a-z]*=' "$HOME/.config/mango/config.conf" \
            | sed 's/^bind[a-z]*=//' \
            | awk -F',' '{ printf "%-22s │ %s %s\n", $1 "+" $2, $3, $4 }' || true
        fi
      }

      build_cheatsheet | rofi -dmenu -i -no-custom -p "󰌌 Keybinds" "''${rasi_args[@]}" >/dev/null || true
    '';
  };

  omarchyMenuPkg = pkgs.writeShellApplication {
    name = "omarchy-menu";
    runtimeInputs = with pkgs; [
      coreutils
      procps
      rofi
      kitty
      hyprpicker
      hyprlock
      systemd
      omarchyScreenshotPkg
      omarchyScreenrecordPkg
      omarchyEmojiPkg
      omarchyClipboardPkg
      omarchyKeybindsPkg
    ];
    text = ''
      RASI="$HOME/.config/rofi/omarchy-hub.rasi"
      [ -f "$RASI" ] || RASI="$HOME/.config/rofi/omarchy-menu.rasi"
      ROFI_ARGS=(-dmenu -i -no-custom)
      [ -f "$RASI" ] && ROFI_ARGS+=(-theme "$RASI")

      DOTFILES_DIR="$HOME/.dotfiles"
      [ -d "$DOTFILES_DIR" ] || DOTFILES_DIR="$HOME/nixy_dots"

      prompt_menu() {
        local title="$1"
        shift
        printf '%s\n' "$@" | rofi "''${ROFI_ARGS[@]}" -p "$title"
      }

      style_menu() {
        local choice
        choice="$(prompt_menu "󰔎 Style" \
          "󰔎  Theme" \
          "󰸉  Background" \
          "󰒝  Next Wallpaper" \
          "󰏘  Dynamic Theme" \
          "󱠂  Auto-Theme" \
          "󰍜  Switch Bar" \
          "󰁍  Back")" || exit 0
        case "$choice" in
          *"  Theme"*) exec set-theme --menu ;;
          *"Background"*) exec omarchy-wallpaper menu ;;
          *"Next Wallpaper"*) exec cycle-wallpaper --next ;;
          *"Dynamic Theme"*) exec omarchy-matugen ;;
          *"Auto-Theme"*) exec omarchy-matugen --toggle-auto ;;
          *"Switch Bar"*) exec omarchy-bar-toggle toggle ;;
          *"Back"*) main_menu ;;
        esac
      }

      capture_menu() {
        local choice
        choice="$(prompt_menu "󰄀 Capture" \
          "󰆞  Region Screenshot" \
          "󰹑  Full Screenshot" \
          "󰻂  Screen Record" \
          "󰈊  Color Picker" \
          "󰁍  Back")" || exit 0
        case "$choice" in
          *"Region Screenshot"*) exec omarchy-screenshot region ;;
          *"Full Screenshot"*) exec omarchy-screenshot full ;;
          *"Screen Record"*) exec omarchy-screenrecord ;;
          *"Color Picker"*) exec hyprpicker -a ;;
          *"Back"*) main_menu ;;
        esac
      }

      setup_menu() {
        local choice
        choice="$(prompt_menu "󰒓 Setup" \
          "  NixOS Flake" \
          "  Neovim Config" \
          "  Hyprland Config" \
          "󰖲  MangoWC Config" \
          "󰍜  Quickshell Bar" \
          "󰁍  Back")" || exit 0
        case "$choice" in
          *"NixOS Flake"*) exec kitty -e nvim "$DOTFILES_DIR/flake.nix" ;;
          *"Neovim"*) exec kitty -e nvim "$HOME/.config/nvim/init.lua" ;;
          *"Hyprland"*) exec kitty -e nvim "$DOTFILES_DIR/modules/hyprland.nix" ;;
          *"MangoWC"*) exec kitty -e nvim "$HOME/.config/mango/config.conf" ;;
          *"Quickshell"*) exec kitty -e nvim "$HOME/.config/quickshell/shell.qml" ;;
          *"Back"*) main_menu ;;
        esac
      }

      system_menu() {
        local choice
        choice="$(prompt_menu "󰐥 System" \
          "󰌾  Lock" \
          "󰤄  Suspend" \
          "󰜉  Reboot" \
          "󰐥  Shutdown" \
          "󰁍  Back")" || exit 0
        case "$choice" in
          *"Lock"*) exec hyprlock ;;
          *"Suspend"*) exec systemctl suspend ;;
          *"Reboot"*) exec systemctl reboot ;;
          *"Shutdown"*) exec systemctl poweroff ;;
          *"Back"*) main_menu ;;
        esac
      }

      main_menu() {
        local choice
        choice="$(prompt_menu " NixOS" \
          "󰀻  Apps  ▸" \
          "󰔎  Style  ▸" \
          "󰄀  Capture  ▸" \
          "󰒓  Setup  ▸" \
          "󰐥  System  ▸" \
          "󰔎  Theme" \
          "󰏘  Dynamic Theme" \
          "󰸉  Background" \
          "󰒝  Next Wallpaper" \
          "󰍜  Switch Bar" \
          "󰆞  Screenshot" \
          "󰻂  Screen Record" \
          "󰈊  Color Picker" \
          "󰞅  Emoji" \
          "󰅌  Clipboard" \
          "󰌌  Keybinds" \
          "  Neovim Config" \
          "  NixOS Flake" \
          "󰌾  Lock" \
          "󰤄  Suspend" \
          "󰜉  Reboot" \
          "󰐥  Shutdown")" || exit 0

        case "$choice" in
          *"Apps  ▸"*) exec rofi -show drun ;;
          *"Style  ▸"*) style_menu ;;
          *"Capture  ▸"*) capture_menu ;;
          *"Setup  ▸"*) setup_menu ;;
          *"System  ▸"*) system_menu ;;
          *"  Theme") exec set-theme --menu ;;
          *"Dynamic Theme"*) exec set-theme dynamic ;;
          *"  Background") exec omarchy-wallpaper menu ;;
          *"Next Wallpaper"*) exec cycle-wallpaper --next ;;
          *"Switch Bar"*) exec omarchy-bar-toggle toggle ;;
          *"Screenshot"*) exec omarchy-screenshot region ;;
          *"Screen Record"*) exec omarchy-screenrecord ;;
          *"Color Picker"*) exec hyprpicker -a ;;
          *"Emoji"*) exec omarchy-emoji ;;
          *"Clipboard"*) exec omarchy-clipboard ;;
          *"Keybinds"*) exec omarchy-keybinds ;;
          *"Neovim Config"*) exec kitty -e nvim "$HOME/.config/nvim/init.lua" ;;
          *"NixOS Flake"*) exec kitty -e nvim "$DOTFILES_DIR/flake.nix" ;;
          *"  Lock") exec hyprlock ;;
          *"Suspend"*) exec systemctl suspend ;;
          *"Reboot"*) exec systemctl reboot ;;
          *"Shutdown"*) exec systemctl poweroff ;;
        esac
      }

      if pgrep -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' >/dev/null 2>&1; then
        pkill -u "$(id -u)" -x '\.?rofi(-unwrapped|-wrapped)?' || true
        exit 0
      fi

      main_menu
    '';
  };
in
{
  programs.rofi = {
    enable = true;
    package = pkgs.rofi;
  };

  home.packages = [
    pkgs.rofimoji
    omarchyMenuPkg
    omarchyEmojiPkg
    omarchyKeybindsPkg
    omarchyClipboardPkg
    omarchyScreenshotPkg
    omarchyScreenrecordPkg
  ];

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
          placeholder: "Search...";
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
          lines: 7;
          spacing: 2px;
          cycle: true;
          dynamic: true;
          scrollbar: false;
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
          lines: 7;
          spacing: 2px;
          cycle: true;
          dynamic: true;
          scrollbar: false;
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
          "$LOCK") hyprlock ;;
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
