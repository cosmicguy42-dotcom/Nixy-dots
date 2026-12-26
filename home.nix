# ==============================================================================
# Home Manager Configuration: home.nix
# Add or remove your user packages right here (one package per line!)
# ==============================================================================

{
  config,
  lib,
  pkgs,
  inputs,
  username ? "mwx",
  ...
}:

let
  helium-pkg = inputs.helium.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  imports = [
    ./modules/hyprland.nix
    ./modules/quickshell.nix
    ./modules/rofi.nix
    ./modules/wallpaper.nix
    ./modules/neovim.nix
    ./modules/terminal.nix
    ./modules/theme.nix
  ];

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "26.11";
  home.sessionPath = [ "$HOME/.local/bin" ];

  programs.home-manager.enable = true;

  # ----------------------------------------------------------------------------
  # User Packages (Strictly One Package Per Line)
  # ----------------------------------------------------------------------------
  home.packages = with pkgs; [
    # --- Web Browsers ---
    librewolf
    helium-pkg

    # --- Messages & Communication ---
    signal-desktop

    # --- Media, Gaming ---
    spotify
    jellyfin-desktop

    # --- Terminal UI (TUI) & Fun CLI ---
    figlet
    pfetch
    pipes-rs
    bluetui
    impala
    fastfetch
    btop
    htop

    # --- Code & Text Editors ---
    neovim

    # --- Version Control ---
    git
    lazygit

    # --- Terminal, Shells & Multiplexer ---
    kitty
    tmux
    fish
    starship

    # --- Hypr / Mango / Wayland Desktop Ecosystem ---
    noctalia
    quickshell
    hyprpicker
    hyprsunset
    xwayland-satellite
    waybar
    rofi
    rofimoji
    dunst
    libnotify
    awww
    matugen
    waypaper
    hyprpaper
    hyprlock
    hypridle
    swaylock-effects
    wl-clipboard
    wl-clip-persist
    cliphist
    wlr-randr
    wev
    woomer
    grim
    slurp
    satty
    wf-recorder
    wl-screenrec
    tesseract
    zbar
    qrencode
    pavucontrol
    brightnessctl
    pamixer
    pulseaudio
    playerctl
    fontconfig
    socat
    networkmanagerapplet
    kdePackages.polkit-kde-agent-1
    adwaita-icon-theme
    papirus-icon-theme
    bibata-cursors
    inotify-tools
    wlogout

    # --- GUI Utilities & File Management ---
    kdePackages.ark
    pcmanfm-qt
    qimgv
    mpv
    yazi
    imagemagick
    ffmpeg

    # --- Development, Compilers, Build & Debugging Tools ---
    android-studio
    android-tools
    ghidra
    clang
    (lib.hiPrio clang-tools)
    gnumake
    cmake
    meson
    ninja
    pkg-config
    gdb
    valgrind
    strace
    ltrace
    rustup
    nodejs
    nim
    tree-sitter
    jdk21

    # --- Networking, Sync & Essential CLI Utilities ---
    tailscale
    rsync
    subversion
    glow
    mdcat
    bat
    multimarkdown
    shellcheck
    tree
    ripgrep
    fd
    jq
    which
    file
    unzip
    zip
    curl
    wget
  ];

  # ----------------------------------------------------------------------------
  # Pointer Cursor, GTK & Session Defaults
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
      "inode/directory" = [ "pcmanfm-qt.desktop" ];
      "text/html" = [ "librewolf.desktop" ];
      "text/xml" = [ "librewolf.desktop" ];
      "application/xhtml+xml" = [ "librewolf.desktop" ];
      "x-scheme-handler/http" = [ "librewolf.desktop" ];
      "x-scheme-handler/https" = [ "librewolf.desktop" ];
      "x-scheme-handler/about" = [ "librewolf.desktop" ];
      "x-scheme-handler/unknown" = [ "librewolf.desktop" ];
    };
  };

  xdg.configFile."mimeapps.list".force = true;
  xdg.configFile."gtk-3.0/settings.ini".force = true;
  xdg.configFile."gtk-4.0/settings.ini".force = true;
}
