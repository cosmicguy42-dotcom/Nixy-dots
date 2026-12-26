{ config, lib, pkgs, host ? "nixos", username ? "mwx", gpuProfile ? "intel-nvidia-prime", intelBusId ? "PCI:0:2:0", nvidiaBusId ? "PCI:1:0:0", ... }:
let
  hasIntelGpu = builtins.elem gpuProfile [ "intel" "intel-nvidia-prime" ];
  hasNvidiaGpu = builtins.elem gpuProfile [ "nvidia" "intel-nvidia-prime" ];
  isPrimeOffload = gpuProfile == "intel-nvidia-prime";
  isAmdGpu = gpuProfile == "amd";
in {
  boot = {
    kernelParams = [ "nmi_watchdog=0" ] ++ lib.optionals hasIntelGpu [ "i915.enable_psr=0" "i915.enable_panel_replay=0" ];
    extraModprobeConfig = "options iwlwifi power_save=1\noptions iwlmvm power_scheme=2\noptions snd_hda_intel power_save=1 power_save_controller=Y\n";
    kernel.sysctl."kernel.sysrq" = 1;
    loader = { systemd-boot = { enable = true; graceful = true; configurationLimit = 5; }; efi.canTouchEfiVariables = false; };
  };
  zramSwap.enable = true;
  programs = { direnv = { enable = true; silent = true; nix-direnv.enable = true; }; hyprland = { enable = true; xwayland.enable = true; withUWSM = false; }; mango.enable = true; umbriel.enable = true; dconf.enable = true; fish.enable = true; zsh.enable = true; nix-ld = { enable = true; libraries = with pkgs; [ stdenv.cc.cc openssl sqlite xz zstd zlib bzip2 curl libGL libx11 libxrandr libxext ]; }; };
  hardware = {
    bluetooth = { enable = true; powerOnBoot = false; };
    graphics = { enable = true; enable32Bit = true; extraPackages = lib.optionals hasIntelGpu (with pkgs; [ intel-media-driver vpl-gpu-rt ]); };
    nvidia = lib.mkIf hasNvidiaGpu { modesetting.enable = true; open = false; nvidiaSettings = true; powerManagement = { enable = true; finegrained = isPrimeOffload; }; package = config.boot.kernelPackages.nvidiaPackages.stable; prime = lib.mkIf isPrimeOffload { offload = { enable = true; enableOffloadCmd = true; }; inherit intelBusId nvidiaBusId; }; };
  };
  console.keyMap = "us";
  networking = { hostName = host; networkmanager = { enable = true; wifi.powersave = true; }; };
  time.timeZone = "Europe/Paris";
  i18n = { defaultLocale = "en_US.UTF-8"; extraLocaleSettings = lib.genAttrs [ "LC_ADDRESS" "LC_IDENTIFICATION" "LC_MEASUREMENT" "LC_MONETARY" "LC_NAME" "LC_NUMERIC" "LC_PAPER" "LC_TELEPHONE" "LC_TIME" ] (_: "fr_FR.UTF-8"); };
  security = { polkit.enable = true; rtkit.enable = true; };
  xdg = {
    portal = { enable = true; extraPortals = with pkgs; [ xdg-desktop-portal-hyprland xdg-desktop-portal-gtk xdg-desktop-portal-wlr ]; };
    mime = { enable = true; defaultApplications = { "text/plain" = "nvim.desktop"; "text/markdown" = "nvim.desktop"; "text/html" = "librewolf.desktop"; "text/xml" = "librewolf.desktop"; "application/xhtml+xml" = "librewolf.desktop"; "x-scheme-handler/http" = "librewolf.desktop"; "x-scheme-handler/https" = "librewolf.desktop"; "x-scheme-handler/about" = "librewolf.desktop"; "x-scheme-handler/unknown" = "librewolf.desktop"; }; };
  };
  services = {
    blueman.enable = false; printing.enable = lib.mkDefault false; power-profiles-daemon.enable = false; pulseaudio.enable = false;
    thermald.enable = hasIntelGpu; udisks2.enable = true; upower.enable = true;
    xserver = { enable = true; videoDrivers = if hasNvidiaGpu then [ "nvidia" ] else if isAmdGpu then [ "amdgpu" ] else [ "modesetting" ]; xkb = { layout = "us"; variant = ""; options = "grp:alt_shift_toggle"; }; };
    pipewire = { enable = true; alsa = { enable = true; support32Bit = true; }; pulse.enable = true; };
    tailscale = { enable = true; extraUpFlags = [ "--accept-routes" ]; };
    udev.extraRules = ''SUBSYSTEM=="power_supply", ATTR{type}=="Mains", RUN+="${pkgs.systemd}/bin/systemctl --no-block start battery-power-hook.service"'';
    tlp = {
      enable = true;
      settings = { CPU_SCALING_GOVERNOR_ON_AC = "powersave"; CPU_SCALING_GOVERNOR_ON_BAT = "powersave"; CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance"; CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power"; CPU_BOOST_ON_AC = 1; CPU_BOOST_ON_BAT = 1; CPU_HWP_DYN_BOOST_ON_AC = 1; CPU_HWP_DYN_BOOST_ON_BAT = 1; CPU_MIN_PERF_ON_AC = 0; CPU_MAX_PERF_ON_AC = 100; CPU_MIN_PERF_ON_BAT = 0; CPU_MAX_PERF_ON_BAT = 70; PLATFORM_PROFILE_ON_AC = "balanced"; PLATFORM_PROFILE_ON_BAT = "low-power"; PCIE_ASPM_ON_AC = "default"; PCIE_ASPM_ON_BAT = "powersupersave"; RUNTIME_PM_ON_AC = "auto"; RUNTIME_PM_ON_BAT = "auto"; USB_AUTOSUSPEND = 1; SATA_LINKPWR_ON_AC = "med_power_with_dipm"; SATA_LINKPWR_ON_BAT = "min_power"; SOUND_POWER_SAVE_ON_AC = 10; SOUND_POWER_SAVE_ON_BAT = 1; SOUND_POWER_SAVE_CONTROLLER = "Y"; WIFI_PWR_ON_AC = "off"; WIFI_PWR_ON_BAT = "on"; WOL_DISABLE = "Y"; NMI_WATCHDOG = 0; DISK_IDLE_SECS_ON_BAT = 2; MAX_LOST_WORK_SECS_ON_BAT = 15; };
    };
    displayManager = {
      defaultSession = "hyprland";
      sddm = { enable = true; wayland.enable = true; theme = "sddm-astronaut-theme"; extraPackages = [ pkgs.sddm-astronaut ]; };
      sessionPackages = [ ((pkgs.runCommand "custom-dwm-session" { } ''
        mkdir -p $out/share/xsessions
        printf '[Desktop Entry]\nName=dwm\nExec=/bin/sh -lc "export PATH=\$HOME/.local/bin:\$PATH; unset NIXOS_OZONE_WL; [ -x \$HOME/.xinitrc ] && exec \$HOME/.xinitrc || exec dwm"\nType=Application\nDesktopNames=dwm\n' > $out/share/xsessions/dwm.desktop
      '').overrideAttrs (_: { passthru.providedSessions = [ "dwm" ]; })) ];
    };
  };
  systemd.services.battery-power-hook = {
    description = "Apply Intel RAPL limits and display refresh rate based on AC/Battery state";
    wantedBy = [ "multi-user.target" "post-resume.target" ]; after = [ "multi-user.target" "post-resume.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = pkgs.writeShellScript "battery-power-hook" ''
        ONLINE="$(cat /sys/class/power_supply/ADP*/online /sys/class/power_supply/AC*/online 2>/dev/null | head -n1 || echo 1)"
        RUNTIME_DIR="/run/user/$(${pkgs.coreutils}/bin/id -u ${lib.escapeShellArg username} 2>/dev/null || echo 1000)"
        if [ "''${ONLINE:-1}" = "0" ]; then P0=15000000; P1=28000000; MODE="1920x1080@60.317001"; else P0=200000000; P1=200000000; MODE="1920x1080@144.419998"; fi
        echo "$P0" > /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw 2>/dev/null || true; echo "$P1" > /sys/class/powercap/intel-rapl:0/constraint_1_power_limit_uw 2>/dev/null || true
        [ -S "$RUNTIME_DIR/wayland-0" ] && ${pkgs.util-linux}/bin/runuser -u ${lib.escapeShellArg username} -- env XDG_RUNTIME_DIR="$RUNTIME_DIR" WAYLAND_DISPLAY=wayland-0 ${pkgs.wlr-randr}/bin/wlr-randr --output eDP-1 --mode "$MODE" 2>/dev/null || true
      '';
    };
  };
  environment = {
    localBinInPath = true;
    systemPackages = with pkgs; [ git curl wget sddm-astronaut gnome-themes-extra glib gsettings-desktop-schemas ];
    sessionVariables = { NIXOS_OZONE_WL = "1"; DEFAULT_BROWSER = "${pkgs.librewolf}/bin/librewolf"; GTK_THEME = "Adwaita-dark"; } // lib.optionalAttrs hasIntelGpu { LIBVA_DRIVER_NAME = "iHD"; } // lib.optionalAttrs isPrimeOffload { MOZ_DRM_DEVICE = "/dev/dri/by-path/pci-0000:00:02.0-render"; };
  };
  users.users.${username} = { isNormalUser = true; description = username; extraGroups = [ "networkmanager" "wheel" "video" "input" ]; shell = pkgs.fish; };
  nixpkgs.config.allowUnfree = true;
  nix = { settings = { experimental-features = [ "nix-command" "flakes" ]; auto-optimise-store = true; }; gc = { automatic = true; dates = "daily"; options = "--delete-older-than 10d"; }; };
  fonts = {
    packages = with pkgs; [ jetbrains-mono nerd-fonts.jetbrains-mono nerd-fonts.terminess-ttf nerd-fonts.symbols-only terminus_font terminus_font_ttf font-awesome noto-fonts noto-fonts-color-emoji symbola ];
    fontconfig.defaultFonts = let s = [ "JetBrainsMono Nerd Font" "Symbols Nerd Font Mono" "Noto Color Emoji" ]; in { monospace = s; sansSerif = s; serif = s; };
  };
  system.stateVersion = "26.05";
}
