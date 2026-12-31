# ==============================================================================
# NixOS Main Configuration: config.nix
# System-level configuration (User packages & tools live in ./home.nix)
# ==============================================================================

{
  config,
  lib,
  pkgs,
  inputs ? null,
  host ? "nixos",
  username ? "mwx",
  desktopProfile ? "maxy",
  gpuProfile ? "intel-nvidia-prime",
  intelBusId ? "PCI:0:2:0",
  nvidiaBusId ? "PCI:1:0:0",
  ...
}:

let
  hasIntelGpu = builtins.elem gpuProfile [
    "intel"
    "intel-nvidia-prime"
  ];
  hasNvidiaGpu = builtins.elem gpuProfile [
    "nvidia"
    "intel-nvidia-prime"
  ];
  isPrimeOffload = gpuProfile == "intel-nvidia-prime";
  isAmdGpu = gpuProfile == "amd";
in
{
  imports = [
    ./modules/fonts.nix
  ];

  # ----------------------------------------------------------------------------
  # 1. Kernel & Hardware Tuning
  # ----------------------------------------------------------------------------
  boot.kernelParams =
    [ "nmi_watchdog=0" ]
    ++ lib.optionals hasIntelGpu [
      "i915.enable_psr=0"
      "i915.enable_panel_replay=0"
    ];

  boot.extraModprobeConfig = ''
    options iwlwifi power_save=1
    options iwlmvm power_scheme=2
    options snd_hda_intel power_save=1 power_save_controller=Y
  '';
  boot.kernel.sysctl."kernel.sysrq" = 1;
  zramSwap.enable = true;

  programs.direnv = {
    enable = true;
    silent = true;
    nix-direnv.enable = true;
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
    settings = {
      General = {
        Experimental = true;
        FastConnectable = true;
        JustWorksRepairing = "always";
      };
    };
  };
  services.blueman.enable = false;

  # ----------------------------------------------------------------------------
  # 2. Graphics & GPU Drivers (Controlled via `gpuProfile` in flake.nix)
  # ----------------------------------------------------------------------------
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = lib.optionals hasIntelGpu (
      with pkgs;
      [
        intel-media-driver
        vpl-gpu-rt
      ]
    );
  };

  services.xserver = {
    enable = true;
    videoDrivers =
      if hasNvidiaGpu then
        [ "nvidia" ]
      else if isAmdGpu then
        [ "amdgpu" ]
      else
        [ "modesetting" ];
    xkb = {
      layout = "us";
      variant = "";
      options = "grp:alt_shift_toggle";
    };
  };
  console.keyMap = "us";

  hardware.nvidia = lib.mkIf hasNvidiaGpu {
    modesetting.enable = true;
    powerManagement = {
      enable = true;
      finegrained = isPrimeOffload;
    };
    open = false;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.stable;

    prime = lib.mkIf isPrimeOffload {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };
      inherit intelBusId nvidiaBusId;
    };
  };

  # ----------------------------------------------------------------------------
  # 3. Bootloader (Dual-Boot Safe UEFI / systemd-boot + Fedora NVMe Chainload)
  # ----------------------------------------------------------------------------
  boot.loader = {
    timeout = 5;
    systemd-boot = {
      enable = true;
      graceful = true;
      configurationLimit = 5;
      extraFiles = {
        "efi/edk2-uefi-shell/shell.efi" = "${pkgs.edk2-uefi-shell}/shell.efi";
        "startup.nsh" = pkgs.writeText "startup.nsh" ''
          @echo -off
          for %i run (0 9)
            if exist fs%i:\EFI\fedora\shimx64.efi then
              fs%i:\EFI\fedora\shimx64.efi
            endif
            if exist fs%i:\EFI\fedora\grubx64.efi then
              fs%i:\EFI\fedora\grubx64.efi
            endif
          endfor
          exit
        '';
      };
      extraEntries."fedora.conf" = ''
        title Fedora Workstation 45
        efi /efi/edk2-uefi-shell/shell.efi
        options -nointerrupt -nomap -noversion -delay 0
        sort-key o_fedora
      '';
    };
    efi.canTouchEfiVariables = false;
  };

  # ----------------------------------------------------------------------------
  # 4. Networking & Laptop Power Management (TLP + Thermald + RAPL Hook)
  # ----------------------------------------------------------------------------
  networking.hostName = host;
  networking.networkmanager = {
    enable = true;
    wifi.powersave = true;
  };

  services.power-profiles-daemon.enable = false;
  services.thermald.enable = hasIntelGpu;
  services.tlp = {
    enable = true;
    settings = {
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
      CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
      CPU_BOOST_ON_AC = 1;
      CPU_BOOST_ON_BAT = 1;
      CPU_HWP_DYN_BOOST_ON_AC = 1;
      CPU_HWP_DYN_BOOST_ON_BAT = 1;
      CPU_MIN_PERF_ON_AC = 0;
      CPU_MAX_PERF_ON_AC = 100;
      CPU_MIN_PERF_ON_BAT = 0;
      CPU_MAX_PERF_ON_BAT = 70;
      PLATFORM_PROFILE_ON_AC = "balanced";
      PLATFORM_PROFILE_ON_BAT = "low-power";
      PCIE_ASPM_ON_AC = "default";
      PCIE_ASPM_ON_BAT = "powersupersave";
      RUNTIME_PM_ON_AC = "auto";
      RUNTIME_PM_ON_BAT = "auto";
      USB_AUTOSUSPEND = 1;
      SATA_LINKPWR_ON_AC = "med_power_with_dipm";
      SATA_LINKPWR_ON_BAT = "min_power";
      SOUND_POWER_SAVE_ON_AC = 10;
      SOUND_POWER_SAVE_ON_BAT = 1;
      SOUND_POWER_SAVE_CONTROLLER = "Y";
      WIFI_PWR_ON_AC = "off";
      WIFI_PWR_ON_BAT = "on";
      WOL_DISABLE = "Y";
      NMI_WATCHDOG = 0;
      DISK_IDLE_SECS_ON_BAT = 2;
      MAX_LOST_WORK_SECS_ON_BAT = 15;
    };
  };

  systemd.services.battery-power-hook = {
    description = "Apply Intel RAPL limits and display refresh rate based on AC/Battery state";
    wantedBy = [
      "multi-user.target"
      "post-resume.target"
    ];
    after = [
      "multi-user.target"
      "post-resume.target"
    ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "battery-power-hook" ''
        ONLINE="$(cat /sys/class/power_supply/ADP*/online /sys/class/power_supply/AC*/online 2>/dev/null | head -n1 || echo 1)"
        RUNTIME_DIR="/run/user/$(${pkgs.coreutils}/bin/id -u ${lib.escapeShellArg username} 2>/dev/null || echo 1000)"
        if [ "''${ONLINE:-1}" = "0" ]; then
          P0=15000000; P1=28000000; MODE="1920x1080@60.317001"
        else
          P0=200000000; P1=200000000; MODE="1920x1080@144.419998"
        fi
        echo "$P0" > /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw 2>/dev/null || true
        echo "$P1" > /sys/class/powercap/intel-rapl:0/constraint_1_power_limit_uw 2>/dev/null || true
        for ws in "$RUNTIME_DIR"/wayland-[0-9]*; do
          case "''${ws##*/}" in
            *.lock|*-awww-daemon*|*-swww*) continue ;;
            wayland-[0-9]*)
              if [ -S "$ws" ]; then
                ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg username} -- env XDG_RUNTIME_DIR="$RUNTIME_DIR" WAYLAND_DISPLAY="''${ws##*/}" ${pkgs.wlr-randr}/bin/wlr-randr --output eDP-1 --mode "$MODE" 2>/dev/null || true
                break
              fi
              ;;
          esac
        done
      '';
    };
  };

  services.udev.extraRules = ''
    SUBSYSTEM=="power_supply", ATTR{type}=="Mains", RUN+="${pkgs.systemd}/bin/systemctl --no-block start battery-power-hook.service"
  '';

  # ----------------------------------------------------------------------------
  # 5. Localization & Timezone
  # ----------------------------------------------------------------------------
  time.timeZone = "Europe/Paris";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "fr_FR.UTF-8";
    LC_IDENTIFICATION = "fr_FR.UTF-8";
    LC_MEASUREMENT = "fr_FR.UTF-8";
    LC_MONETARY = "fr_FR.UTF-8";
    LC_NAME = "fr_FR.UTF-8";
    LC_NUMERIC = "fr_FR.UTF-8";
    LC_PAPER = "fr_FR.UTF-8";
    LC_TELEPHONE = "fr_FR.UTF-8";
    LC_TIME = "fr_FR.UTF-8";
  };

  # ----------------------------------------------------------------------------
  # 6. Desktop Environment: Hyprland, Mango, Umbriel, dwm & SDDM
  # ----------------------------------------------------------------------------
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
    withUWSM = false;
  };
  programs.mango.enable = true;
  programs.umbriel.enable = true;

  services.displayManager.sessionPackages = [
    (
      (pkgs.runCommand "custom-dwm-session" { } ''
        mkdir -p $out/share/xsessions
        cat > $out/share/xsessions/dwm.desktop <<'EOF'
        [Desktop Entry]
        Name=dwm
        Comment=Dynamic window manager (dwm)
        Exec=/bin/sh -lc 'export PATH="$HOME/.local/bin:$PATH"; unset NIXOS_OZONE_WL; if [ -x "$HOME/.xinitrc" ]; then exec "$HOME/.xinitrc"; else exec dwm; fi'
        Type=Application
        DesktopNames=dwm
        EOF
      '').overrideAttrs
      (_: { passthru.providedSessions = [ "dwm" ]; })
    )
  ];

  environment.sessionVariables = {
    NIXOS_OZONE_WL = "1";
    DEFAULT_BROWSER = "${pkgs.librewolf}/bin/librewolf";
    GTK_THEME = "Adwaita-dark";
  }
  // lib.optionalAttrs hasIntelGpu { LIBVA_DRIVER_NAME = "iHD"; }
  // lib.optionalAttrs isPrimeOffload { MOZ_DRM_DEVICE = "/dev/dri/by-path/pci-0000:00:02.0-render"; };

  xdg.mime = {
    enable = true;
    defaultApplications = {
      "text/plain" = "nvim.desktop";
      "text/markdown" = "nvim.desktop";
      "text/html" = "librewolf.desktop";
      "text/xml" = "librewolf.desktop";
      "application/xhtml+xml" = "librewolf.desktop";
      "x-scheme-handler/http" = "librewolf.desktop";
      "x-scheme-handler/https" = "librewolf.desktop";
      "x-scheme-handler/about" = "librewolf.desktop";
      "x-scheme-handler/unknown" = "librewolf.desktop";
    };
  };

  services.displayManager = {
    defaultSession = "hyprland";
    sddm = {
      enable = true;
      wayland.enable = true;
      theme = "sddm-astronaut-theme";
      extraPackages = with pkgs; [
        sddm-astronaut
      ];
    };
  };

  security.polkit.enable = true;
  security.pam.services.hyprlock = { };
  programs.dconf.enable = true;
  services.flatpak.enable = true;

  xdg.portal = {
    enable = true;
    wlr.enable = true;
    extraPortals = with pkgs; [
      xdg-desktop-portal-hyprland
      xdg-desktop-portal-gtk
      xdg-desktop-portal-wlr
    ];
    config = {
      common = {
        default = [ "gtk" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
      };
      mango = lib.mkForce {
        default = [ "gtk" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.Inhibit" = [ "gtk" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "none" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "none" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
        "org.freedesktop.impl.portal.Secret" = [ "gnome-keyring" ];
      };
      wlroots = {
        default = [ "gtk" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.Inhibit" = [ "gtk" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "none" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "none" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
      };
      hyprland = {
        default = [
          "hyprland"
          "gtk"
        ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "hyprland" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "hyprland" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "hyprland" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "hyprland" ];
      };
      niri = {
        default = [ "gtk" ];
        "org.freedesktop.impl.portal.Settings" = [ "gtk" ];
        "org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
        "org.freedesktop.impl.portal.GlobalShortcuts" = [ "none" ];
        "org.freedesktop.impl.portal.InputCapture" = [ "none" ];
        "org.freedesktop.impl.portal.ScreenCast" = [ "wlr" ];
        "org.freedesktop.impl.portal.Screenshot" = [ "wlr" ];
      };
    };
  };

  systemd.user.services.xdg-desktop-portal-gtk.serviceConfig = {
    Restart = "on-failure";
    RestartSec = 1;
  };

  # ----------------------------------------------------------------------------
  # 7. Audio & Printing (PipeWire)
  # ----------------------------------------------------------------------------
  services.printing.enable = lib.mkDefault false;
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa = {
      enable = true;
      support32Bit = true;
    };
    pulse.enable = true;
    wireplumber.extraConfig."10-bluez" = {
      "monitor.bluez.properties" = {
        "bluez5.enable-sbc-xq" = true;
        "bluez5.enable-msbc" = true;
        "bluez5.enable-hw-volume" = true;
        "bluez5.roles" = [
          "a2dp_sink"
          "a2dp_source"
          "bap_sink"
          "bap_source"
          "hsp_hs"
          "hsp_ag"
          "hfp_hf"
          "hfp_ag"
        ];
      };
    };
  };

  # ----------------------------------------------------------------------------
  # 8. User Account & Tailscale
  # ----------------------------------------------------------------------------
  users.users.${username} = {
    isNormalUser = true;
    description = username;
    extraGroups = [
      "networkmanager"
      "wheel"
      "video"
      "input"
      "docker"
      "wireshark"
    ];
    shell = pkgs.fish;
  };

  services.tailscale = {
    enable = true;
    extraUpFlags = [ "--accept-routes" ];
  };

  # ----------------------------------------------------------------------------
  # 9. Nix Settings, System Packages, nix-ld & AppImage
  # ----------------------------------------------------------------------------
  nixpkgs.config.allowUnfree = true;
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "daily";
    options = "--delete-older-than 10d";
  };
  environment.localBinInPath = true;
  environment.pathsToLink = [
    "/share/icons"
    "/share/applications"
    "/share/pixmaps"
  ];

  environment.systemPackages = with pkgs; [
    git
    curl
    wget
    cifs-utils
    sddm-astronaut
    dconf
    gnome-themes-extra
    glib
    gsettings-desktop-schemas
  ];

  programs.nix-ld = {
    enable = true;
    libraries = with pkgs; [
      stdenv.cc.cc
      openssl
      nettle
      gmp
      libsodium
      sqlite
      xz
      zstd
      zlib
      bzip2
      libpcap
      pcsclite
      curl
      libssh2
      libGL
      libGLU
      freeglut
      libx11
      libxrandr
      libxext
      libxft
      libxinerama
      imlib2
    ];
  };

  programs.appimage = {
    enable = true;
    binfmt = true;
    package = pkgs.appimage-run.override {
      extraPkgs = pkgs: [
        pkgs.icu
      ];
    };
  };

  # ----------------------------------------------------------------------------
  # 10. Additional Services & Fonts
  # ----------------------------------------------------------------------------
  virtualisation.docker.enable = true;
  services.udisks2.enable = true;
  services.upower.enable = true;
  programs.fish.enable = true;
  programs.zsh.enable = true;

  environment.shellAliases = {
    nixy-rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#nixy";
    maxy-rebuild = "sudo nixos-rebuild switch --flake /etc/nixos#maxy";
  };

  fonts.packages = with pkgs; [
    rubik
    inter
    jetbrains-mono
    nerd-fonts.jetbrains-mono
    nerd-fonts.terminess-ttf
    nerd-fonts.symbols-only
    terminus_font
    terminus_font_ttf
    spleen
    cozette
    font-awesome
    noto-fonts
    noto-fonts-color-emoji
    symbola
  ];

  fonts.fontconfig.defaultFonts =
    let
      stack = [
        "JetBrainsMono Nerd Font"
        "Symbols Nerd Font Mono"
        "Noto Color Emoji"
      ];
    in
    {
      monospace = stack;
      sansSerif = stack;
      serif = stack;
    };

  # ----------------------------------------------------------------------------
  # 11. NixOS System Release Version
  # ----------------------------------------------------------------------------
  system.stateVersion = "26.05";
}
