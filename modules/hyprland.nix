# ==============================================================================
# Module: modules/hyprland.nix
# Sharp 0px Omarchy Hyprland compositor (`active_opacity = 1.0`,
# `inactive_opacity = 0.92`), keybinds, `swww-daemon` + `~/.cache/current-wallpaper`
# restore, `hyprlock`, `hypridle`, and `hyprsunset` (Quickshell is the sole bar).
# Zero hardcoded user paths — uses `${config.home.homeDirectory}` / `$HOME` / `~`.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  homeDir = config.home.homeDirectory;
  polkitAgent = "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1";

  azertyKeys = [
    {
      ws = "1";
      num = "1";
      az = "ampersand";
    }
    {
      ws = "2";
      num = "2";
      az = "eacute";
    }
    {
      ws = "3";
      num = "3";
      az = "quotedbl";
    }
    {
      ws = "4";
      num = "4";
      az = "apostrophe";
    }
    {
      ws = "5";
      num = "5";
      az = "parenleft";
    }
    {
      ws = "6";
      num = "6";
      az = "minus";
    }
    {
      ws = "7";
      num = "7";
      az = "egrave";
    }
    {
      ws = "8";
      num = "8";
      az = "underscore";
    }
    {
      ws = "9";
      num = "9";
      az = "ccedilla";
    }
    {
      ws = "10";
      num = "0";
      az = "agrave";
    }
  ];

  workspaceBinds = lib.concatMap (k: [
    "$mainMod, ${k.num}, workspace, ${k.ws}"
    "$mainMod, ${k.az}, workspace, ${k.ws}"
    "$mainMod SHIFT, ${k.num}, movetoworkspace, ${k.ws}"
    "$mainMod SHIFT, ${k.az}, movetoworkspace, ${k.ws}"
  ]) azertyKeys;
in
{
  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "hyprlang";
    sourceFirst = false;
    systemd.enable = true;
    xwayland.enable = true;

    settings = {
      "$mainMod" = "SUPER";

      monitor = [
        "eDP-1, preferred, auto, 1.2"
        ", preferred, auto, 1"
      ];

      env = [
        "XCURSOR_THEME,Bibata-Modern-Ice"
        "XCURSOR_SIZE,24"
        "HYPRCURSOR_THEME,Bibata-Modern-Ice"
        "HYPRCURSOR_SIZE,24"
        "NIXOS_OZONE_WL,1"
        "GDK_BACKEND,wayland,x11,*"
        "QT_QPA_PLATFORM,wayland;xcb"
        "SDL_VIDEODRIVER,wayland"
        "CLUTTER_BACKEND,wayland"
        "XDG_CURRENT_DESKTOP,Hyprland"
        "XDG_SESSION_TYPE,wayland"
        "XDG_SESSION_DESKTOP,Hyprland"
      ];

      exec-once = [
        polkitAgent
        "dunst"
        "swww-daemon"
        "sh -c 'sleep 0.3 && if [ -f \"$HOME/.cache/current-wallpaper\" ]; then swww img \"$(head -n 1 \"$HOME/.cache/current-wallpaper\")\" --transition-type fade --transition-duration 0.4; else cycle-wallpaper --restore; fi'"
        "wl-paste --type text --watch cliphist store"
        "wl-paste --type image --watch cliphist store"
        "wl-clip-persist --clipboard regular"
        "quickshell-bar start"
      ];

      general = {
        gaps_in = 3;
        gaps_out = 6;
        border_size = 2;
        "col.active_border" = "rgba(7aa2f7ee)";
        "col.inactive_border" = "rgba(3b4261aa)";
        resize_on_border = true;
        allow_tearing = false;
        layout = "dwindle";
      };

      decoration = {
        rounding = 0;
        rounding_power = 0;
        active_opacity = 1.0;
        inactive_opacity = 0.92;
        fullscreen_opacity = 1.0;

        shadow = {
          enabled = true;
          range = 20;
          render_power = 3;
          color = "rgba(00000066)";
        };

        blur = {
          enabled = true;
          size = 6;
          passes = 3;
          vibrancy = 0.1696;
        };
      };

      animations = {
        enabled = true;
        bezier = [
          "easeOutQuint, 0.23, 1, 0.32, 1"
          "easeInOutCubic, 0.65, 0.05, 0.36, 1"
          "linear, 0, 0, 1, 1"
          "almostLinear, 0.5, 0.5, 0.75, 1.0"
          "quick, 0.15, 0, 0.1, 1"
          "omarchySnap, 0.05, 0.9, 0.1, 1.0"
        ];
        animation = [
          "global, 1, 8, default"
          "border, 1, 4, easeOutQuint"
          "windows, 1, 3.4, omarchySnap, popin 86%"
          "windowsIn, 1, 3.0, easeOutQuint, popin 86%"
          "windowsOut, 1, 2.4, quick, popin 90%"
          "windowsMove, 1, 3.0, easeOutQuint, slide"
          "fadeIn, 1, 2.4, almostLinear"
          "fadeOut, 1, 2.0, almostLinear"
          "fade, 1, 2.4, quick"
          "layers, 1, 2.6, easeOutQuint, fade"
          "layersIn, 1, 2.6, easeOutQuint, fade"
          "layersOut, 1, 2.0, linear, fade"
          "workspaces, 1, 2.8, easeOutQuint, slide"
          "specialWorkspace, 1, 2.8, easeOutQuint, slidevert"
        ];
      };

      input = {
        kb_layout = "us,fr";
        kb_options = "grp:alt_shift_toggle";
        numlock_by_default = true;
        follow_mouse = 1;
        sensitivity = 0;

        touchpad = {
          natural_scroll = true;
          tap-to-click = true;
          disable_while_typing = true;
        };
      };

      dwindle = {
        pseudotile = true;
        preserve_split = true;
        force_split = 2;
      };

      master = {
        new_status = "master";
      };

      misc = {
        force_default_wallpaper = 0;
        disable_hyprland_logo = true;
        disable_splash_rendering = true;
      };

      xwayland = {
        force_zero_scaling = true;
      };

      windowrule = [
        "suppress_event maximize, match:class .*"
        "float on, match:class ^(floating-btop|floating-tui|tui\\.floating\\..*)$"
        "center on, match:class ^(floating-btop|floating-tui|tui\\.floating\\..*)$"
        "size 920 620, match:class ^(floating-btop|floating-tui|tui\\.floating\\..*)$"
        "float on, match:class ^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|pavucontrol|.blueman-manager-wrapped|blueman-manager|nm-connection-editor)$"
        "center on, match:class ^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|pavucontrol|.blueman-manager-wrapped|blueman-manager|nm-connection-editor)$"
        "size 880 600, match:class ^(xdg-desktop-portal-gtk|org\\.pulseaudio\\.pavucontrol|pavucontrol|.blueman-manager-wrapped|blueman-manager|nm-connection-editor)$"
        "float on, match:title ^(Picture[- ]in[- ]Picture)$"
        "pin on, match:title ^(Picture[- ]in[- ]Picture)$"
        "keep_aspect_ratio on, match:title ^(Picture[- ]in[- ]Picture)$"
        "size 600 338, match:title ^(Picture[- ]in[- ]Picture)$"
        "opacity 1.0 override 1.0 override, match:class ^(mpv|qimgv)$"
      ];

      layerrule = [
        "no_anim on, match:namespace ^(omarchy-bar|omarchy-osd|rofi|selection|dunst)$"
      ];

      bind =
        [
          # --- Core Launchers & Controls ---
          "$mainMod, Return, exec, kitty"
          "$mainMod ALT, Return, exec, sh -c 'kitty --directory \"$(omarchy-cmd-terminal-cwd)\"'"
          "$mainMod, Space, exec, omarchy-menu"
          "$mainMod, R, exec, pkill -x rofi || rofi -show drun"
          "$mainMod CTRL, O, exec, omarchy-menu --menu toggle"
          "$mainMod CTRL, C, exec, omarchy-menu --menu capture"
          "$mainMod, W, exec, omarchy-wallpaper menu"
          "$mainMod SHIFT, W, exec, omarchy-wallpaper menu"
          "$mainMod CTRL, Space, exec, cycle-wallpaper"
          "$mainMod SHIFT, T, exec, set-theme --menu"
          "$mainMod CTRL, E, exec, omarchy-emoji"
          "$mainMod CTRL, V, exec, omarchy-clipboard"
          "CTRL ALT, K, exec, omarchy-keybinds"

          # --- Everyday Apps ---
          "$mainMod, E, exec, pcmanfm-qt"
          "$mainMod, Y, exec, kitty -e yazi"
          "$mainMod, B, exec, librewolf"
          "$mainMod, N, exec, spotify"
          "$mainMod, T, exec, kitty --class floating-btop -e btop"
          "$mainMod, L, exec, omarchy-lock"
          "$mainMod, P, exec, ~/.config/rofi/powermenu.sh"
          "$mainMod SHIFT, R, exec, quickshell-bar restart"

          # --- Window Management, Pop-Out & Omarchy Toggles ---
          "$mainMod, Q, killactive,"
          "$mainMod, F, togglefloating,"
          "$mainMod, V, togglefloating,"
          "$mainMod, O, exec, omarchy-window-pop"
          "$mainMod SHIFT, F, fullscreen, 0"
          "$mainMod, M, fullscreen, 1"
          "$mainMod, J, togglesplit,"
          "$mainMod, S, togglespecialworkspace, magic"
          "$mainMod SHIFT, S, movetoworkspace, special:magic"
          "$mainMod SHIFT, BackSpace, exec, omarchy-toggle-gaps"
          "$mainMod SHIFT, Space, exec, omarchy-bar-toggle visibility"
          "$mainMod CTRL, I, exec, omarchy-toggle-idle"
          "$mainMod ALT, I, exec, omarchy-toggle-idle"
          "$mainMod CTRL, N, exec, omarchy-toggle-nightlight"
          "$mainMod, comma, exec, dunstctl close"
          "$mainMod SHIFT, comma, exec, dunstctl close-all"
          "$mainMod CTRL ALT, comma, exec, omarchy-toggle-dnd"
          "$mainMod, slash, exec, omarchy-monitor-scale up"
          "$mainMod ALT, slash, exec, omarchy-monitor-scale down"
          "$mainMod SHIFT, E, exit,"

          # --- Directional Focus & Window Movement ---
          "$mainMod, left, movefocus, l"
          "$mainMod, right, movefocus, r"
          "$mainMod, up, movefocus, u"
          "$mainMod, down, movefocus, d"
          "$mainMod SHIFT, left, movewindow, l"
          "$mainMod SHIFT, right, movewindow, r"
          "$mainMod SHIFT, up, movewindow, u"
          "$mainMod SHIFT, down, movewindow, d"

          # --- Workspace Relative & Scroll Navigation ---
          "$mainMod, Tab, workspace, previous"
          "$mainMod, mouse_down, workspace, e+1"
          "$mainMod, mouse_up, workspace, e-1"

          # --- Screenshots, OCR, Color Picker & Screen Recording ---
          ", Print, exec, omarchy-screenshot smart"
          "SHIFT, Print, exec, omarchy-screenshot full"
          "$mainMod, Print, exec, omarchy-screenshot full"
          "CTRL, Print, exec, omarchy-screenshot window"
          "$mainMod CTRL, Print, exec, omarchy-ocr"
          "$mainMod SHIFT, Print, exec, hyprpicker -a"
          "ALT, Print, exec, omarchy-screenrecord region"
          "$mainMod ALT, Print, exec, omarchy-screenrecord both-audio"
        ]
        ++ workspaceBinds;

      bindm = [
        "$mainMod, mouse:272, movewindow"
        "$mainMod, mouse:273, resizewindow"
      ];

      bindel = [
        ", XF86AudioRaiseVolume, exec, omarchy-audio-volume raise"
        ", XF86AudioLowerVolume, exec, omarchy-audio-volume lower"
        ", XF86MonBrightnessUp, exec, omarchy-brightness up"
        ", XF86MonBrightnessDown, exec, omarchy-brightness down"
        ", XF86KbdBrightnessUp, exec, omarchy-brightness --kbd up"
        ", XF86KbdBrightnessDown, exec, omarchy-brightness --kbd down"
      ];

      bindl = [
        ", XF86AudioMute, exec, omarchy-audio-volume mute-toggle"
        "SHIFT, XF86AudioMute, exec, omarchy-audio-switch"
        ", XF86AudioMicMute, exec, omarchy-audio-volume mic-mute"
        ", XF86AudioNext, exec, playerctl next"
        ", XF86AudioPause, exec, playerctl play-pause"
        ", XF86AudioPlay, exec, playerctl play-pause"
        ", XF86AudioPrev, exec, playerctl previous"
      ];
    };

    extraConfig = ''
      source = ~/.config/current-theme/hyprland.conf
    '';
  };

  # Optional MangoWC parity reference snippet
  xdg.configFile."omarchy/mango-keybinds.conf".text = ''
    bind=SUPER,space,spawn,omarchy-menu
    bind=SUPER,r,spawn_shell,pkill -x rofi || rofi -show drun
    bind=SUPER,q,killclient
    bind=SUPER,f,togglefloating
    bind=SUPER,e,spawn,pcmanfm-qt
    bind=SUPER,n,spawn,spotify
    bind=SUPER,w,spawn,omarchy-wallpaper menu
    bind=SUPER+SHIFT,w,spawn,omarchy-wallpaper menu
    bind=SUPER+CTRL,space,spawn,cycle-wallpaper
    bind=SUPER+ALT,i,spawn,omarchy-toggle-idle
    bind=SUPER+CTRL,n,spawn,omarchy-toggle-nightlight
    bind=SUPER+CTRL,e,spawn,omarchy-emoji
    bind=SUPER+CTRL,v,spawn,omarchy-clipboard
    bind=CTRL+ALT,k,spawn,omarchy-keybinds
    bind=NONE,Print,spawn,omarchy-screenshot smart
    bind=SUPER,Print,spawn,omarchy-screenshot full
    bind=ALT,Print,spawn,omarchy-screenrecord region
  '';

  # Seed writable ~/.config/mango on fresh installs while preserving existing Mango setup
  home.activation.omarchySeedMango = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -f "$HOME/.config/mango/config.conf" ]; then
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$HOME/.config/mango"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/cp -r "${./mango}/." "$HOME/.config/mango/"
      $DRY_RUN_CMD ${pkgs.coreutils}/bin/chmod -R u+w "$HOME/.config/mango"
    fi
  '';

  # ----------------------------------------------------------------------------
  # Hypridle, Hyprlock & Hyprsunset (Respects Stay-Awake Indicator State)
  # ----------------------------------------------------------------------------
  services.hypridle = {
    enable = true;
    settings = {
      general = {
        lock_cmd = "omarchy-lock";
        before_sleep_cmd = "loginctl lock-session";
        after_sleep_cmd = "hyprctl dispatch dpms on || true";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = 300;
          on-timeout = "sh -c '[ -f \"$HOME/.local/state/omarchy/indicators/stay-awake\" ] || brightnessctl -s set 20%'";
          on-resume = "brightnessctl -r";
        }
        {
          timeout = 600;
          on-timeout = "sh -c '[ -f \"$HOME/.local/state/omarchy/indicators/stay-awake\" ] || loginctl lock-session'";
        }
        {
          timeout = 900;
          on-timeout = "sh -c '[ -f \"$HOME/.local/state/omarchy/indicators/stay-awake\" ] || hyprctl dispatch dpms off'";
          on-resume = "hyprctl dispatch dpms on";
        }
        {
          timeout = 1800;
          on-timeout = "sh -c '[ -f \"$HOME/.local/state/omarchy/indicators/stay-awake\" ] || systemctl suspend'";
        }
      ];
    };
  };

  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        disable_loading_bar = true;
        hide_cursor = true;
        grace = 0;
        no_fade_in = false;
      };

      background = [
        {
          monitor = "";
          path = "~/.config/omarchy/current/wallpaper";
          color = "rgba(26, 27, 38, 1.0)";
          blur_passes = 2;
          blur_size = 4;
        }
      ];

      label = [
        {
          monitor = "";
          text = "";
          color = "rgba(122, 162, 247, 0.95)";
          font_size = 28;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, 128";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = "cmd[update:60000] LC_TIME=C date +\"%A\" | tr '[:lower:]' '[:upper:]'";
          color = "rgba(192, 202, 245, 0.95)";
          font_size = 54;
          font_family = "JetBrainsMono Nerd Font Bold";
          position = "0, 58";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = "$TIME";
          color = "rgba(169, 177, 214, 0.90)";
          font_size = 16;
          font_family = "JetBrainsMono Nerd Font";
          position = "0, -4";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [
        {
          monitor = "";
          size = "280, 44";
          outline_thickness = 2;
          dots_size = 0.26;
          dots_spacing = 0.22;
          dots_center = true;
          dots_rounding = 0;
          rounding = 0;
          outer_color = "rgba(122, 162, 247, 0.95)";
          inner_color = "rgba(26, 27, 38, 0.88)";
          font_color = "rgba(192, 202, 245, 1.0)";
          check_color = "rgba(158, 206, 106, 1.0)";
          fail_color = "rgba(247, 118, 142, 1.0)";
          fade_on_empty = true;
          placeholder_text = "<i></i>";
          hide_input = false;
          position = "0, -88";
          halign = "center";
          valign = "center";
        }
      ];
    };
  };

  services.hyprsunset = {
    enable = true;
    settings = {
      max-gamma = 150;
      profile = [
        {
          time = "07:30";
          identity = true;
        }
        {
          time = "21:00";
          temperature = 4500;
          gamma = 0.95;
        }
      ];
    };
  };

  # ----------------------------------------------------------------------------
  # Sharp 0px Waybar (Optional Alternate Bar via `omarchy-bar-toggle`, 1% step)
  # ----------------------------------------------------------------------------
  programs.waybar = {
    enable = true;
    systemd.enable = false;

    settings = {
      mainBar = {
        reload_style_on_change = true;
        layer = "top";
        position = "top";
        height = 27;
        spacing = 0;
        margin-top = 0;
        margin-left = 0;
        margin-right = 0;

        modules-left = [
          "custom/nixos"
          "hyprland/workspaces"
          "ext/workspaces"
        ];

        modules-center = [
          "clock"
          "custom/screenrecording"
        ];

        modules-right = [
          "tray"
          "bluetooth"
          "network"
          "pulseaudio"
          "cpu"
          "memory"
          "battery"
        ];

        "custom/nixos" = {
          format = "";
          tooltip-format = " NixOS Control Hub (Super+Space)\nRight-click: Switch Theme";
          on-click = "omarchy-menu";
          on-click-right = "set-theme --menu";
          on-click-middle = "omarchy-wallpaper menu";
        };

        "hyprland/workspaces" = {
          on-click = "activate";
          on-scroll-up = "hyprctl dispatch workspace e-1";
          on-scroll-down = "hyprctl dispatch workspace e+1";
          format = "{icon}";
          format-icons = {
            "1" = "1";
            "2" = "2";
            "3" = "3";
            "4" = "4";
            "5" = "5";
            "6" = "6";
            "7" = "7";
            "8" = "8";
            "9" = "9";
            "10" = "0";
            active = "󱓻";
            default = "";
          };
          persistent-workspaces = {
            "*" = 5;
          };
        };

        "ext/workspaces" = {
          on-click = "activate";
          ignore-hidden = false;
          sort-by-id = true;
          format = "{name}";
        };

        clock = {
          format = "{:%A %H:%M}";
          format-alt = "{:%d %B W%V %Y}";
          tooltip-format = "<tt><small>{calendar}</small></tt>";
        };

        "custom/screenrecording" = {
          exec = ''if pgrep -x wf-recorder >/dev/null 2>&1; then printf '{"text":"󰻂 REC","tooltip":"Recording active (click to stop)","class":"active"}\n'; else printf '{"text":"","class":"idle"}\n'; fi'';
          return-type = "json";
          interval = 2;
          signal = 8;
          on-click = "omarchy-screenrecord";
        };

        cpu = {
          interval = 2;
          format = "󰍛 {usage}%";
          tooltip-format = "CPU Usage: {usage}%\nClick: Open floating btop";
          on-click = "kitty --class floating-btop -e btop";
          states = {
            warning = 80;
            critical = 95;
          };
        };

        memory = {
          interval = 3;
          format = "󰘚 {percentage}%";
          tooltip-format = "RAM: {used:0.1f} GiB / {total:0.1f} GiB ({percentage}%)\nClick: Open floating btop";
          on-click = "kitty --class floating-btop -e btop";
          states = {
            warning = 75;
            critical = 90;
          };
        };

        network = {
          format-icons = [
            "󰤯"
            "󰤟"
            "󰤢"
            "󰤥"
            "󰤨"
          ];
          format-wifi = "{icon}";
          format-ethernet = "󰀂";
          format-disconnected = "󰤮";
          tooltip-format-wifi = "{essid} ({signalStrength}%)\nIP: {ipaddr}/{cidr}";
          tooltip-format-ethernet = "{ifname}\nIP: {ipaddr}/{cidr}";
          tooltip-format-disconnected = "Disconnected";
          on-click = "kitty --class floating-tui -e impala";
        };

        bluetooth = {
          format = "";
          format-disabled = "󰂲";
          format-off = "󰂲";
          format-connected = "󰂱";
          on-click = "kitty --class floating-tui -e bluetui";
        };

        pulseaudio = {
          format = "{icon} {volume}%";
          format-muted = " muted";
          scroll-step = 1;
          format-icons = {
            headphone = "";
            default = [
              ""
              ""
              ""
            ];
          };
          on-click = "omarchy-audio-volume mute-toggle";
          on-click-right = "pavucontrol";
          on-scroll-up = "omarchy-audio-volume raise";
          on-scroll-down = "omarchy-audio-volume lower";
        };

        battery = {
          interval = 5;
          states = {
            warning = 20;
            critical = 10;
          };
          format = "{icon} {capacity}%";
          format-charging = "󰂄 {capacity}%";
          format-plugged = " {capacity}%";
          format-full = "󰁹 {capacity}%";
          tooltip-format-discharging = "{power:>1.1f}W↓ · {capacity}% ({timeTo})";
          tooltip-format-charging = "{power:>1.1f}W↑ · {capacity}% ({timeTo})";
          on-click = "$HOME/.config/rofi/powermenu.sh";
          on-click-right = "omarchy-lock";
          on-scroll-up = "omarchy-brightness up";
          on-scroll-down = "omarchy-brightness down";
          format-icons = [
            "󰁺"
            "󰁻"
            "󰁼"
            "󰁽"
            "󰁾"
            "󰁿"
            "󰂀"
            "󰂁"
            "󰂂"
            "󰁹"
          ];
        };

        tray = {
          icon-size = 15;
          spacing = 8;
        };
      };
    };

    style = ''
      @import "${config.home.homeDirectory}/.config/current-theme/waybar.css";

      * {
        border: none;
        border-radius: 0px;
        min-height: 0;
        font-family: "JetBrainsMono Nerd Font", monospace;
        font-size: 12px;
      }

      window#waybar {
        background-color: @background;
        color: @foreground;
        border-bottom: 1px solid @border;
      }

      tooltip {
        background-color: @bg-alt;
        color: @foreground;
        border: 1px solid @accent;
        border-radius: 0px;
      }

      tooltip label {
        color: @foreground;
        padding: 4px 6px;
      }

      #custom-nixos {
        color: @accent;
        font-size: 14px;
        padding: 0 12px 0 10px;
      }

      #workspaces button {
        padding: 0 7px;
        margin: 0;
        background-color: transparent;
        color: @muted;
        border-radius: 0px;
        border-bottom: 2px solid transparent;
      }

      #workspaces button.occupied {
        color: @fg-dim;
      }

      #workspaces button.active {
        color: @accent;
        background-color: @surface;
        border-bottom: 2px solid @accent;
      }

      #workspaces button.urgent {
        color: @urgent;
        border-bottom: 2px solid @urgent;
      }

      #clock {
        color: @foreground;
        font-weight: 600;
        padding: 0 10px;
      }

      #custom-screenrecording.active {
        color: @urgent;
        font-weight: 700;
        padding: 0 8px;
      }

      #tray,
      #bluetooth,
      #network,
      #pulseaudio,
      #cpu,
      #memory,
      #battery {
        padding: 0 8px;
        margin: 0 1px;
        color: @foreground;
      }

      #bluetooth:hover,
      #network:hover,
      #pulseaudio:hover,
      #cpu:hover,
      #memory:hover,
      #battery:hover,
      #clock:hover {
        background-color: @surface;
        color: @accent;
      }

      #pulseaudio.muted,
      #network.disconnected,
      #bluetooth.disabled,
      #bluetooth.off {
        color: @muted;
      }

      #battery.charging,
      #battery.plugged {
        color: @green;
      }

      #cpu.warning,
      #memory.warning,
      #battery.warning:not(.charging) {
        color: @yellow;
      }

      #cpu.critical,
      #memory.critical,
      #battery.critical:not(.charging) {
        color: @urgent;
      }
    '';
  };
}
