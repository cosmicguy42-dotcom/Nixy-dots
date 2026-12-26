{ config, lib, pkgs, username ? "mwx", ... }:
{
  imports = [ ../modules/hyprland.nix ../modules/quickshell.nix ../modules/rofi.nix ../modules/wallpaper.nix ../modules/neovim.nix ../modules/terminal.nix ../modules/theme.nix ];
  programs.home-manager.enable = true;

  home = {
    inherit username;
    homeDirectory = "/home/${username}";
    stateVersion = "26.11";
    sessionPath = [ "$HOME/.local/bin" ];
    sessionVariables = { EDITOR = "nvim"; VISUAL = "nvim"; TERMINAL = "kitty"; XCURSOR_THEME = "Bibata-Modern-Ice"; XCURSOR_SIZE = 24; HYPRCURSOR_THEME = "Bibata-Modern-Ice"; HYPRCURSOR_SIZE = 24; };
    pointerCursor = { enable = true; package = pkgs.bibata-cursors; name = "Bibata-Modern-Ice"; size = 24; gtk.enable = true; x11.enable = true; hyprcursor.enable = true; };
    packages = with pkgs; [
      librewolf spotify pcmanfm-qt qimgv mpv btop fastfetch impala bluetui
      dunst libnotify wl-clipboard wl-clip-persist cliphist grim slurp satty wf-recorder hyprpicker hyprsunset
      tesseract zbar qrencode pulseaudio fontconfig socat pavucontrol brightnessctl pamixer playerctl wlr-randr
      kdePackages.polkit-kde-agent-1 adwaita-icon-theme papirus-icon-theme bibata-cursors
      feh xclip xsetroot xrandr xinit xrdb git jq file which tree unzip zip rsync curl wget shellcheck fish starship tailscale
    ];
  };

  gtk = {
    enable = true; colorScheme = "dark";
    theme = { name = "Adwaita-dark"; package = pkgs.gnome-themes-extra; };
    iconTheme = { name = "Papirus-Dark"; package = pkgs.papirus-icon-theme; };
    font = { name = "JetBrainsMono Nerd Font"; size = 10; };
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/plain" = [ "nvim.desktop" ]; "text/markdown" = [ "nvim.desktop" ]; "text/x-shellscript" = [ "nvim.desktop" ];
      "application/x-shellscript" = [ "nvim.desktop" ]; "application/json" = [ "nvim.desktop" ]; "inode/directory" = [ "pcmanfm-qt.desktop" ];
      "text/html" = [ "librewolf.desktop" ]; "text/xml" = [ "librewolf.desktop" ]; "application/xhtml+xml" = [ "librewolf.desktop" ];
      "x-scheme-handler/http" = [ "librewolf.desktop" ]; "x-scheme-handler/https" = [ "librewolf.desktop" ];
      "x-scheme-handler/about" = [ "librewolf.desktop" ]; "x-scheme-handler/unknown" = [ "librewolf.desktop" ];
    };
  };
}
