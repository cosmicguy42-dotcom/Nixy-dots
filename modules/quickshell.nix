# ==============================================================================
# Module: quickshell.nix
# Builds quickshell-bar CLI; QML sources live in ../config/quickshell/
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
    text = builtins.readFile ../scripts/quickshell-bar.sh;
  };
in
{
  home.packages = [
    quickshellBarPkg
  ];
}
