# ==============================================================================
# Home Manager Entrypoint: home/default.nix
# Bloat-free terminal-first Omarchy desktop environment with zero hardcoded user
# paths — adapts automatically to `username` in flake.nix.
# ==============================================================================

{
  config,
  lib,
  pkgs,
  username ? "mwx",
  ...
}:

{
  imports = [
    ../modules/hyprland.nix
    ../modules/quickshell.nix
    ../modules/rofi.nix
    ../modules/wallpaper.nix
    ../modules/neovim.nix
    ../modules/terminal.nix
    ../modules/theme.nix
  ];

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "26.11";

  programs.home-manager.enable = true;
  home.sessionPath = [ "$HOME/.local/bin" ];

  # ----------------------------------------------------------------------------
  # Pointer Cursor & GTK Theme Consistency
  # ----------------------------------------------------------------------------
  home.pointerCursor = {
    enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Ice";
    size = 24;
    gtk.enable = true;
    x11.enable = true;
    hyprcursor.enable = true;
  };

  gtk = {
    enable = true;
    colorScheme = "dark";
    theme = {
      name = "Adwaita-dark";
      package = pkgs.gnome-themes-extra;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    font = {
      name = "JetBrainsMono Nerd Font";
      size = 10;
    };
  };

  # ----------------------------------------------------------------------------
  # Session Environment & MIME Defaults
  # ----------------------------------------------------------------------------
  home.sessionVariables = {
    EDITOR = "nvim";
    VISUAL = "nvim";
    TERMINAL = "kitty";
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = 24;
    HYPRCURSOR_THEME = "Bibata-Modern-Ice";
    HYPRCURSOR_SIZE = 24;
  };

  xdg.mimeApps = {
    enable = true;
    defaultApplications = {
      "text/plain" = [ "nvim.desktop" ];
      "text/markdown" = [ "nvim.desktop" ];
      "text/x-shellscript" = [ "nvim.desktop" ];
      "application/x-shellscript" = [ "nvim.desktop" ];
      "application/json" = [ "nvim.desktop" ];
      "text/html" = [ "librewolf.desktop" ];
      "text/xml" = [ "librewolf.desktop" ];
      "application/xhtml+xml" = [ "librewolf.desktop" ];
      "x-scheme-handler/http" = [ "librewolf.desktop" ];
      "x-scheme-handler/https" = [ "librewolf.desktop" ];
      "x-scheme-handler/about" = [ "librewolf.desktop" ];
      "x-scheme-handler/unknown" = [ "librewolf.desktop" ];
      "inode/directory" = [ "pcmanfm-qt.desktop" ];
    };
  };

  # ----------------------------------------------------------------------------
  # Lean Core Terminal-First Desktop Packages (Zero Bloat)
  # ----------------------------------------------------------------------------
  home.packages = with pkgs; [
    # --- Essential Web Browser, Media & Lightweight File Manager ---
    librewolf
    spotify
    pcmanfm-qt
    qimgv
    mpv

    # --- TUI System Monitors & Device Managers ---
    btop
    htop
    fastfetch
    impala
    bluetui

    # --- Wayland Capture, Clipboard, Notifications & Controls ---
    dunst
    libnotify
    wl-clipboard
    wl-clip-persist
    cliphist
    grim
    slurp
    satty
    wf-recorder
    hyprpicker
    hyprsunset
    tesseract
    zbar
    qrencode
    pulseaudio
    fontconfig
    socat
    pavucontrol
    brightnessctl
    pamixer
    playerctl
    wlr-randr
    wlogout
    kdePackages.polkit-kde-agent-1
    adwaita-icon-theme
    papirus-icon-theme
    bibata-cursors

    # --- X11 / dwm Compatibility Utilities ---
    feh
    xclip
    xsetroot
    xrandr
    xinit
    xrdb

    # --- Core CLI Utilities ---
    git
    jq
    file
    which
    tree
    unzip
    zip
    rsync
    curl
    wget
    shellcheck
    fish
    starship
    tailscale
  ];
}
