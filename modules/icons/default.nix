# ==============================================================================
# Module: icons/default.nix
# Builds translucent unicolor frosted glass macOS icon themes (`Maxy-Mono-Blue`
# & `Maxy-Mono-Dark`) for `maxy`, and restores `Papirus-Dark` cleanly for `nixy`.
# ==============================================================================
#
# LESSON LEARNED — DARK MODE INVARIANT (DO NOT VIOLATE!)
# ------------------------------------------------------------------------------
# Why GTK4, Libadwaita, and Helium (Chromium) previously fell into white/light
# mode, and the permanent invariants enforced across this stack:
#
# 1. Bare `gsettings` WITHOUT `GSETTINGS_SCHEMA_DIR` silently fails on NixOS
#    window managers (MangoWC, Hyprland, Niri):
#    Non-GNOME sessions do not export `GSETTINGS_SCHEMA_DIR` globally, so
#    `gsettings set org.gnome.desktop.interface ... >/dev/null 2>&1 || true`
#    exits with "No schemas installed" and silently drops dark-mode / icon
#    updates. Every script and activation hook MUST pass an explicit store
#    `gsettingsSchemaDir` AND write directly via `${pkgs.dconf}/bin/dconf write`
#    (`/org/gnome/desktop/interface/{color-scheme,gtk-theme,icon-theme}`).
#
# 2. Both `xdg-desktop-portal` (`org.freedesktop.portal.Settings` -> `gtk`) AND
#    `dconf` (`'prefer-dark'`) are mandatory for Chromium/Helium & GTK 4.24+:
#    - Chromium/Helium queries `org.freedesktop.portal.Desktop` ->
#      `org.freedesktop.portal.Settings.Read("org.freedesktop.appearance",
#      "color-scheme")` (`<uint32 1>` = dark) AND extracts Linux native theme
#      colors from GTK 4 (`LinuxUi`).
#    - In GTK 4.24+, built-in `Default/gtk.css` and `Default/gtk-dark.css` use
#      `@media (prefers-color-scheme: dark)` (fed by `xdg-desktop-portal-gtk`)
#      to choose `Default-dark.css` vs `Default-light.css`. If the portal is
#      unreachable or unrouted, BOTH Helium and GTK 4 fall back to white/light!
#
# 3. Explicit GTK 3 & GTK 4 `settings.ini` + Non-Destructive Frosted CSS:
#    - Home Manager >= 26.05 leaves `gtk.gtk4.theme` unset by default, omitting
#      `gtk-theme-name=Adwaita-dark` from `~/.config/gtk-4.0/settings.ini`
#      unless `gtk.gtk4.extraConfig.gtk-theme-name = "Adwaita-dark"` is set.
#    - GTK 3 (`libgtk-3`) provides `Adwaita/gtk-contained-dark.css`, whereas
#      GTK 4.24 (`libgtk-4`) uses `Default/Default-dark.css` + Libadwaita named
#      `@define-color` tokens. Custom frosted `gtk.css` MUST be split cleanly
#      between GTK 3 and GTK 4 so dark tokens and file-chooser dialogs (used by
#      Helium) never render unthemed or light.
#
# 4. Never run headless Wayland compositor tests on the live user D-Bus session:
#    Exiting an unisolated headless compositor stops `graphical-session.target`
#    and unsets `WAYLAND_DISPLAY` in `systemd --user`, causing D-Bus activation
#    of `xdg-desktop-portal.service` (`Requisite=graphical-session.target`) to
#    fail with `NameHasNoOwner` and dropping Helium into white mode.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  inputs,
  desktopProfile ? "maxy",
  ...
}:

let
  isMaxy = desktopProfile == "maxy";
  defaultIconTheme = if isMaxy then "Maxy-Mono-Blue" else "Papirus-Dark";

  gsettingsSchemaDir = "${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas";

  heliumPkg = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # Installed GUI & desktop packages scanned at build time so zero `.desktop`
  # entries ever fall through to rainbow `hicolor` icons.
  scannedDesktopPackages = with pkgs; [
    librewolf
    heliumPkg
    signal-desktop
    spotify
    jellyfin-desktop
    neovim
    kitty
    btop
    htop
    noctalia
    quickshell
    waybar
    rofi
    rofimoji
    dunst
    waypaper
    satty
    pavucontrol
    networkmanagerapplet
    kdePackages.polkit-kde-agent-1
    kdePackages.ark
    pcmanfm-qt
    qimgv
    mpv
    yazi
    android-studio
    ghidra
    wlogout
  ];

  pkgListFile = pkgs.writeText "maxy-scanned-icon-pkgs.txt" (
    lib.concatMapStringsSep "\n" toString scannedDesktopPackages + "\n"
  );

  pythonWithPillow = pkgs.python3.withPackages (ps: [ ps.pillow ]);

  maxyIconsPkg =
    pkgs.runCommand "maxy-frosted-icons"
      {
        nativeBuildInputs = [
          pythonWithPillow
          pkgs.librsvg
          pkgs.gtk3
        ];
      }
      ''
        mkdir -p "$out/share/icons"
        python3 ${./generate_icons.py} \
          --whitesur-root "${pkgs.whitesur-icon-theme}/share/icons" \
          --papirus-root "${pkgs.papirus-icon-theme}/share/icons/Papirus" \
          --pkg-list-file "${pkgListFile}" \
          --rsvg-convert "${pkgs.librsvg}/bin/rsvg-convert" \
          --out-dir "$out/share/icons"

        gtk-update-icon-cache -f -t "$out/share/icons/Maxy-Mono-Blue"
        gtk-update-icon-cache -f -t "$out/share/icons/Maxy-Mono-Dark"
      '';

  # Live CLI switcher: `maxy-icon-theme {blue|dark|toggle|status}`
  maxyIconThemeCli = pkgs.writeShellApplication {
    name = "maxy-icon-theme";
    runtimeInputs = with pkgs; [
      coreutils
      dconf
      glib
      gnugrep
      gnused
      procps
    ];
    text = ''
      state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
      cfg_dir="''${XDG_CONFIG_HOME:-$HOME/.config}"
      mkdir -p "$state_dir"

      current_theme="Maxy-Mono-Blue"
      if [ -f "$state_dir/icon-variant" ]; then
        case "$(tr -d '[:space:]' < "$state_dir/icon-variant")" in
          dark|Maxy-Mono-Dark) current_theme="Maxy-Mono-Dark" ;;
          *) current_theme="Maxy-Mono-Blue" ;;
        esac
      elif [ -f "$state_dir/icon-theme" ]; then
        current_theme="$(tr -d '[:space:]' < "$state_dir/icon-theme")"
      fi

      mode="''${1:-status}"
      case "$mode" in
        blue|Maxy-Mono-Blue)
          target_theme="Maxy-Mono-Blue"
          target_variant="blue"
          ;;
        dark|grey|gray|Maxy-Mono-Dark)
          target_theme="Maxy-Mono-Dark"
          target_variant="dark"
          ;;
        toggle)
          if [ "$current_theme" = "Maxy-Mono-Dark" ]; then
            target_theme="Maxy-Mono-Blue"
            target_variant="blue"
          else
            target_theme="Maxy-Mono-Dark"
            target_variant="dark"
          fi
          ;;
        status|get)
          printf '%s\n' "$current_theme"
          exit 0
          ;;
        -h|--help|help)
          printf 'Usage: maxy-icon-theme [blue|dark|toggle|status]\n'
          exit 0
          ;;
        *)
          printf 'Unknown icon palette "%s" (expected: blue, dark, toggle, status)\n' "$mode" >&2
          exit 1
          ;;
      esac

      printf '%s\n' "$target_theme" > "$state_dir/icon-theme"
      printf '%s\n' "$target_variant" > "$state_dir/icon-variant"

      # Safe copy-on-write helper so /nix/store symlinks in ~/.config never fail with EROFS
      ensure_gtk_ini() {
        local file="$1" is_gtk4="$2" dir tmp
        dir="$(dirname "$file")"
        mkdir -p "$dir"
        tmp="$(mktemp "$dir/.gtk-ini.XXXXXX")"
        if [ -e "$file" ]; then
          sed \
            -e "s|^gtk-icon-theme-name=.*|gtk-icon-theme-name=$target_theme|" \
            -e "s|^gtk-theme-name=.*|gtk-theme-name=Adwaita-dark|" \
            -e "s|^gtk-interface-color-scheme=.*|gtk-interface-color-scheme=dark|" \
            -e "s|^gtk-application-prefer-dark-theme=.*|gtk-application-prefer-dark-theme=1|" \
            "$file" > "$tmp"
          if [ "$is_gtk4" -eq 0 ]; then
            sed -i '/^gtk-interface-color-scheme=/d' "$tmp"
          fi
          grep -q '^\[Settings\]' "$tmp" || sed -i '1i [Settings]' "$tmp"
          grep -q '^gtk-icon-theme-name=' "$tmp" || printf 'gtk-icon-theme-name=%s\n' "$target_theme" >> "$tmp"
          grep -q '^gtk-theme-name=' "$tmp" || printf 'gtk-theme-name=Adwaita-dark\n' >> "$tmp"
          if [ "$is_gtk4" -eq 1 ]; then
            grep -q '^gtk-interface-color-scheme=' "$tmp" || printf 'gtk-interface-color-scheme=dark\n' >> "$tmp"
          fi
          grep -q '^gtk-application-prefer-dark-theme=' "$tmp" || printf 'gtk-application-prefer-dark-theme=1\n' >> "$tmp"
        else
          cat > "$tmp" <<EOF
[Settings]
gtk-application-prefer-dark-theme=1
gtk-cursor-theme-name=Bibata-Modern-Ice
gtk-cursor-theme-size=24
gtk-font-name=JetBrainsMono Nerd Font 10
gtk-icon-theme-name=$target_theme
gtk-theme-name=Adwaita-dark
EOF
          if [ "$is_gtk4" -eq 1 ]; then
            printf 'gtk-interface-color-scheme=dark\n' >> "$tmp"
          fi
        fi
        chmod 0644 "$tmp"
        rm -f "$file"
        mv -f "$tmp" "$file"
      }

      replace_kv() {
        local file="$1" pattern="$2" replacement="$3" tmp
        [ -e "$file" ] || return 0
        tmp="$(mktemp "$file.XXXXXX")"
        sed "s|$pattern|$replacement|g" "$file" > "$tmp"
        chmod 0644 "$tmp"
        mv -f "$tmp" "$file"
      }

      ensure_gtk_ini "$cfg_dir/gtk-3.0/settings.ini" 0
      ensure_gtk_ini "$cfg_dir/gtk-4.0/settings.ini" 1

      for qfile in "$cfg_dir/qt5ct/qt5ct.conf" "$cfg_dir/qt6ct/qt6ct.conf"; do
        if [ -e "$qfile" ]; then
          replace_kv "$qfile" '^icon_theme=.*' "icon_theme=$target_theme"
        fi
      done

      if [ -e "$cfg_dir/kdeglobals" ]; then
        replace_kv "$cfg_dir/kdeglobals" '^Theme=.*' "Theme=$target_theme"
      fi

      for rfile in "$cfg_dir/current-theme/rofi.rasi" "$cfg_dir/rofi/omarchy-colors.rasi"; do
        if [ -f "$rfile" ] && [ ! -L "$rfile" ]; then
          replace_kv "$rfile" 'icon-theme:[[:space:]]*"[^"]*"' "icon-theme: \"$target_theme\""
        fi
      done

      uid_num="$(id -u)"
      export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$uid_num}"
      if [ -z "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
        export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
      fi

      if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        dconf write /org/gnome/desktop/interface/color-scheme "'prefer-dark'" >/dev/null 2>&1 || true
        dconf write /org/gnome/desktop/interface/gtk-theme "'Adwaita-dark'" >/dev/null 2>&1 || true
        dconf write /org/gnome/desktop/interface/icon-theme "'$target_theme'" >/dev/null 2>&1 || true
        GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" gsettings set org.gnome.desktop.interface color-scheme "prefer-dark" >/dev/null 2>&1 || true
        GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark" >/dev/null 2>&1 || true
        GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" gsettings set org.gnome.desktop.interface icon-theme "$target_theme" >/dev/null 2>&1 || true
      fi

      printf 'Active icon theme -> %s\n' "$target_theme"
    '';
  };

  frostedGtkCommonRules = ''
    headerbar,
    .titlebar {
      background-color: rgba(24, 27, 35, 0.92);
      background-image: none;
      color: #eceff4;
      border-bottom: 1px solid rgba(255, 255, 255, 0.10);
      box-shadow: inset 0 1px 0 rgba(255, 255, 255, 0.06);
    }

    .navigation-sidebar,
    .sidebar,
    placessidebar,
    stacksidebar {
      background-color: rgba(18, 20, 27, 0.94);
      color: #eceff4;
      border-right: 1px solid rgba(255, 255, 255, 0.08);
    }

    popover.background,
    popover > contents,
    menu,
    .menu,
    .context-menu {
      background-color: rgba(24, 27, 35, 0.96);
      color: #eceff4;
      border-radius: 12px;
      border: 1px solid rgba(255, 255, 255, 0.12);
    }

    card,
    .card,
    list.boxed-list {
      background-color: rgba(255, 255, 255, 0.06);
      color: #eceff4;
      border-radius: 12px;
      border: 1px solid rgba(255, 255, 255, 0.10);
    }

    button {
      border-radius: 9px;
    }

    entry {
      background-color: rgba(255, 255, 255, 0.07);
      color: #eceff4;
      border-radius: 9px;
      border: 1px solid rgba(255, 255, 255, 0.12);
    }
  '';

  # GTK 3: Explicitly import built-in Adwaita-dark base before frosted dark accents
  # so Helium/GTK3 file dialogs and fallback widgets are guaranteed 100% dark.
  frostedGtk3Css = ''
    /* Maxy Frosted Dark macOS Glass Styling (GTK 3 — Adwaita-dark base) */
    @import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained-dark.css");

    @define-color theme_bg_color #161820;
    @define-color theme_fg_color #eceff4;
    @define-color theme_base_color #12141b;
    @define-color theme_text_color #eceff4;

    window.background,
    dialog.background,
    messagedialog.background,
    filechooser {
      background-color: #161820;
      color: #eceff4;
    }

    ${frostedGtkCommonRules}
  '';

  # GTK 4 / Libadwaita: Pin dark @define-color palette tokens without importing
  # GTK3-only resources so both GTK 4.24 Default-dark and Libadwaita stay dark.
  frostedGtk4Css = ''
    /* Maxy Frosted Dark macOS Glass Styling (GTK 4 & Libadwaita dark tokens) */
    @define-color window_bg_color #161820;
    @define-color window_fg_color #eceff4;
    @define-color view_bg_color #12141b;
    @define-color view_fg_color #eceff4;
    @define-color headerbar_bg_color #191c25;
    @define-color headerbar_fg_color #eceff4;
    @define-color headerbar_backdrop_color #151820;
    @define-color sidebar_bg_color #13151d;
    @define-color sidebar_fg_color #eceff4;
    @define-color sidebar_backdrop_color #11131a;
    @define-color secondary_sidebar_bg_color #141720;
    @define-color secondary_sidebar_fg_color #eceff4;
    @define-color card_bg_color rgba(255, 255, 255, 0.06);
    @define-color card_fg_color #eceff4;
    @define-color dialog_bg_color #181b24;
    @define-color dialog_fg_color #eceff4;
    @define-color popover_bg_color #1a1d26;
    @define-color popover_fg_color #eceff4;

    ${frostedGtkCommonRules}
  '';

  qtctConfText = themeName: ''
    [Appearance]
    color_scheme_path=
    custom_palette=false
    icon_theme=${themeName}
    standard_dialogs=default
    style=Adwaita-Dark

    [Fonts]
    fixed="JetBrainsMono Nerd Font,10,-1,5,50,0,0,0,0,0"
    general="JetBrainsMono Nerd Font,10,-1,5,50,0,0,0,0,0"

    [Interface]
    activate_item_on_single_click=1
    buttonbox_layout=0
    cursor_flash_time=1000
    dialog_buttons_have_icons=1
    double_click_interval=400
    gui_effects=@Invalid()
    keyboard_scheme=2
    menus_have_icons=true
    show_shortcuts_in_context_menus=true
    stylesheets=@Invalid()
    toolbutton_style=4
    underline_shortcut=1
    wheel_scroll_lines=3
  '';
in
{
  home.packages =
    (
      if isMaxy then
        [
          maxyIconsPkg
          maxyIconThemeCli
        ]
      else
        [
          pkgs.papirus-icon-theme
        ]
    )
    ++ [
      pkgs.dconf
      pkgs.glib
      pkgs.gnome-themes-extra
      pkgs.gsettings-desktop-schemas
      pkgs.qt6Packages.qt6ct
      pkgs.libsForQt5.qt5ct
      pkgs.adwaita-qt
      pkgs.adwaita-qt6
    ];

  gtk = {
    enable = true;
    colorScheme = "dark";
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 10;
    };
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
    iconTheme =
      if isMaxy then
        {
          name = "Maxy-Mono-Blue";
          package = maxyIconsPkg;
        }
      else
        {
          name = "Papirus-Dark";
          package = pkgs.papirus-icon-theme;
        };
    gtk3.extraConfig = {
      gtk-application-prefer-dark-theme = 1;
    };
    gtk4.extraConfig = {
      gtk-application-prefer-dark-theme = 1;
      gtk-theme-name = "Adwaita-dark";
    };
  };

  qt = {
    enable = true;
    platformTheme.name = "qtct";
    style.name = "adwaita-dark";
  };

  dconf.settings."org/gnome/desktop/interface" = {
    gtk-theme = "Adwaita-dark";
    icon-theme = defaultIconTheme;
    color-scheme = "prefer-dark";
  };

  xdg.configFile =
    {
      "gtk-3.0/settings.ini".force = true;
      "gtk-4.0/settings.ini".force = true;
      "qt5ct/qt5ct.conf" = {
        force = true;
        text = qtctConfText defaultIconTheme;
      };
      "qt6ct/qt6ct.conf" = {
        force = true;
        text = qtctConfText defaultIconTheme;
      };
      "kdeglobals" = {
        force = true;
        text = ''
          [General]
          ColorScheme=AdwaitaDark

          [Icons]
          Theme=${defaultIconTheme}

          [KDE]
          LookAndFeelPackage=org.kde.breezedark.desktop
          SingleClick=false
          widgetStyle=Adwaita-Dark
        '';
      };
    }
    // lib.optionalAttrs isMaxy {
      "gtk-3.0/gtk.css" = {
        force = true;
        text = frostedGtk3Css;
      };
      "gtk-4.0/gtk.css" = {
        force = true;
        text = frostedGtk4Css;
      };
    };

  # Sync live DConf + GSettings (with explicit GSETTINGS_SCHEMA_DIR) & clean
  # stale Maxy GTK CSS overrides when switching to `nixy`.
  home.activation.omarchySyncIconTheme =
    lib.hm.dag.entryAfter
      [
        "writeBoundary"
        "linkGeneration"
      ]
      ''
        state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/omarchy"
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/mkdir -p "$state_dir"
        active_icon_theme="${defaultIconTheme}"
        ${lib.optionalString isMaxy ''
          if [ -f "$state_dir/icon-variant" ]; then
            case "$(${pkgs.coreutils}/bin/tr -d '[:space:]' < "$state_dir/icon-variant")" in
              dark|Maxy-Mono-Dark) active_icon_theme="Maxy-Mono-Dark" ;;
              *) active_icon_theme="Maxy-Mono-Blue" ;;
            esac
          else
            $DRY_RUN_CMD ${pkgs.coreutils}/bin/printf 'blue\n' > "$state_dir/icon-variant"
          fi
        ''}
        $DRY_RUN_CMD ${pkgs.coreutils}/bin/printf '%s\n' "$active_icon_theme" > "$state_dir/icon-theme"

        ${lib.optionalString (!isMaxy) ''
          for gcss in "$HOME/.config/gtk-3.0/gtk.css" "$HOME/.config/gtk-4.0/gtk.css"; do
            if [ -L "$gcss" ] || ( [ -f "$gcss" ] && ${pkgs.gnugrep}/bin/grep -q "Maxy Frosted Dark" "$gcss" 2>/dev/null ); then
              $DRY_RUN_CMD ${pkgs.coreutils}/bin/rm -f "$gcss"
            fi
          done
        ''}

        if [ -z "''${DRY_RUN:-}" ]; then
          uid_num="$(${pkgs.coreutils}/bin/id -u)"
          export XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$uid_num}"
          if [ -z "''${DBUS_SESSION_BUS_ADDRESS:-}" ] && [ -S "$XDG_RUNTIME_DIR/bus" ]; then
            export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
          fi
          if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
            ${pkgs.dconf}/bin/dconf write /org/gnome/desktop/interface/color-scheme "'prefer-dark'" >/dev/null 2>&1 || true
            ${pkgs.dconf}/bin/dconf write /org/gnome/desktop/interface/gtk-theme "'Adwaita-dark'" >/dev/null 2>&1 || true
            ${pkgs.dconf}/bin/dconf write /org/gnome/desktop/interface/icon-theme "'$active_icon_theme'" >/dev/null 2>&1 || true
            GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface color-scheme "prefer-dark" >/dev/null 2>&1 || true
            GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface gtk-theme "Adwaita-dark" >/dev/null 2>&1 || true
            GSETTINGS_SCHEMA_DIR="${gsettingsSchemaDir}" ${pkgs.glib}/bin/gsettings set org.gnome.desktop.interface icon-theme "$active_icon_theme" >/dev/null 2>&1 || true
          fi
        fi
      '';
}
