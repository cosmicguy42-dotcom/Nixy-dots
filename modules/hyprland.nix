# ==============================================================================
# Module: hyprland.nix
# Provides Polkit KDE authentication wrapper; configs live in ../config/{hypr,mango,waybar,niri}/
# ==============================================================================

{
  config,
  lib,
  pkgs,
  ...
}:

let
  polkitKdeAgentPkg = pkgs.writeShellScriptBin "polkit-kde-agent" ''
    exec "${pkgs.kdePackages.polkit-kde-agent-1}/libexec/polkit-kde-authentication-agent-1" "$@"
  '';
in
{
  home.packages = [
    polkitKdeAgentPkg
  ];
}
