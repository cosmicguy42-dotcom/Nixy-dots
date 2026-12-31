# ==============================================================================
# Module: quickshell.nix
# Builds Qt6/SVG/XDG-wrapped quickshell-bar CLI for active desktopProfile
# ==============================================================================

{
  config,
  lib,
  pkgs,
  username ? "mwx",
  desktopProfile ? "maxy",
  ...
}:

let
  scriptsSrc = if desktopProfile == "nixy" then ../profiles/nixy/scripts else ../scripts;

  qtSvgPluginDir = "${pkgs.qt6.qtsvg}/${pkgs.qt6.qtbase.qtPluginPrefix}";
  qt6ctPluginDir = "${pkgs.qt6Packages.qt6ct}/${pkgs.qt6.qtbase.qtPluginPrefix}";

  qsRuntimeDeps = with pkgs; [
    cava
    playerctl
    networkmanager
    bluez
    wireplumber
    brightnessctl
    pamixer
    pulseaudio
    libnotify
    glib
    findutils
    gawk
    gnugrep
    gnused
    coreutils
    procps
    systemd
    util-linux
  ];

  qsRuntimeBinPath = lib.makeBinPath qsRuntimeDeps;
  userSharePrefix = "/etc/profiles/per-user/${username}/share:/run/current-system/sw/share";
  userBinPrefix = "/etc/profiles/per-user/${username}/bin:/run/current-system/sw/bin";

  # Wrap `quickshell` so `quickshell-bar.service` (spawned via `systemd-run --user`)
  # ALWAYS inherits `cava`/`playerctl`/`nmcli`/`bluetoothctl`/`wpctl`/`brightnessctl`
  # BEFORE `$HOME/.local/bin`, Qt6 `qtsvg` imageformats/iconengines plugins, and
  # `/etc/profiles/per-user/${username}/share` in `XDG_DATA_DIRS`.
  quickshellWrapped = pkgs.symlinkJoin {
    name = "quickshell-qt6-wrapped";
    paths = [ pkgs.quickshell ];
    postBuild = ''
      rm -f "$out/bin/quickshell"
      cat > "$out/bin/quickshell" <<'EOF'
      #!${pkgs.runtimeShell}
      export PATH="${qsRuntimeBinPath}:${userBinPrefix}:$PATH:$HOME/.local/bin"
      case ":''${QT_PLUGIN_PATH:-}:" in
        *":${qtSvgPluginDir}:"*) ;;
        *) export QT_PLUGIN_PATH="''${QT_PLUGIN_PATH:+''${QT_PLUGIN_PATH}:}${qtSvgPluginDir}:${qt6ctPluginDir}" ;;
      esac
      case ":''${XDG_DATA_DIRS:-}:" in
        *":/etc/profiles/per-user/${username}/share:"*) ;;
        *) export XDG_DATA_DIRS="${userSharePrefix}''${XDG_DATA_DIRS:+:''${XDG_DATA_DIRS}}" ;;
      esac
      exec "${pkgs.quickshell}/bin/quickshell" "$@"
      EOF
      chmod 0755 "$out/bin/quickshell"
    '';
  };

  rawBarScript = builtins.readFile (scriptsSrc + "/quickshell-bar.sh");
  strippedBarScript =
    lib.removePrefix "#!/usr/bin/env bash\n" (lib.removePrefix "#!/bin/bash\n" rawBarScript);
  barScriptBody = builtins.replaceStrings
    [ ''export PATH="$HOME/.local/bin:'' ]
    [ ''export PATH="${quickshellWrapped}/bin:${qsRuntimeBinPath}:'' ]
    strippedBarScript;

  quickshellBarPkg = pkgs.writeShellApplication {
    name = "quickshell-bar";
    runtimeInputs = [ quickshellWrapped ] ++ qsRuntimeDeps;
    text = ''
      export PATH="${quickshellWrapped}/bin:${qsRuntimeBinPath}:${userBinPrefix}:$PATH:$HOME/.local/bin"
      case ":''${QT_PLUGIN_PATH:-}:" in
        *":${qtSvgPluginDir}:"*) ;;
        *) export QT_PLUGIN_PATH="''${QT_PLUGIN_PATH:+''${QT_PLUGIN_PATH}:}${qtSvgPluginDir}:${qt6ctPluginDir}" ;;
      esac
      case ":''${XDG_DATA_DIRS:-}:" in
        *":/etc/profiles/per-user/${username}/share:"*) ;;
        *) export XDG_DATA_DIRS="${userSharePrefix}''${XDG_DATA_DIRS:+:''${XDG_DATA_DIRS}}" ;;
      esac
    ''
    + barScriptBody;
  };
in
{
  home.packages = [
    quickshellBarPkg
  ];
}
