# ==============================================================================
# Module: modules/quickshell.nix
# Bundles the complete Omarchy Quickshell status bar (`pragma Singleton`
# `Theme.qml` with `FileView { watchChanges: true }` + `IpcHandler`) and
# `quickshell-bar` launcher while keeping `~/.config/quickshell/colors.json`
# as a real writable mutable file (never a `/nix/store` symlink).
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  quickshellBarPkg = pkgs.writeShellApplication {
    name = "quickshell-bar";
    runtimeInputs = with pkgs; [
      coreutils
      gnugrep
      gnused
      procps
      systemd
      util-linux
      quickshell
    ];
    text = builtins.readFile ./quickshell/quickshell-bar.sh;
  };

  rootFiles = [
    "shell.qml"
    "qmldir"
    "Theme.qml"
    "Services.qml"
  ];

  componentFiles = [
    "qmldir"
    "AudioIcon.qml"
    "BarIconButton.qml"
    "BarWindow.qml"
    "BatteryIcon.qml"
    "BluetoothIcon.qml"
    "CalendarPopup.qml"
    "ClockWidget.qml"
    "CpuIcon.qml"
    "IndicatorsWidget.qml"
    "KeyboardLayoutIcon.qml"
    "MicIcon.qml"
    "NetworkIcon.qml"
    "OmarchyLogo.qml"
    "OpticalGlyph.qml"
    "OsdOverlay.qml"
    "RamIcon.qml"
    "TailscaleMark.qml"
    "TooltipPopup.qml"
    "TrayExpander.qml"
    "Workspaces.qml"
  ];
in
{
  home.packages = [
    pkgs.quickshell
    quickshellBarPkg
  ];

  xdg.configFile =
    (lib.genAttrs (map (f: "quickshell/${f}") rootFiles) (target: {
      source = ./quickshell/${lib.removePrefix "quickshell/" target};
    }))
    // (lib.genAttrs (map (f: "quickshell/components/${f}") componentFiles) (target: {
      source = ./quickshell/${lib.removePrefix "quickshell/" target};
    }));
}
