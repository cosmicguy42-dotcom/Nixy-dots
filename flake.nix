{
  description = "NixOS + Home Manager Omarchy configuration flake (nixy & maxy profiles)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    helium = {
      url = "github:schembriaiden/helium-browser-nix-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      home-manager,
      ...
    }@inputs:
    let
      # Machine settings (change these when deploying to another PC)
      host = "nixos";
      username = "mwx";
      system = "x86_64-linux";
      # gpuProfile: "intel-nvidia-prime" | "intel" | "amd" | "nvidia" | "generic"
      gpuProfile = "intel-nvidia-prime";
      intelBusId = "PCI:0:2:0";
      nvidiaBusId = "PCI:1:0:0";

      mkSystem =
        desktopProfile:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit
              inputs
              host
              username
              desktopProfile
              gpuProfile
              intelBusId
              nvidiaBusId
              ;
          };
          modules = [
            ./hardware-configuration.nix
            ./config.nix

            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "hm-bak";
              home-manager.extraSpecialArgs = {
                inherit
                  inputs
                  host
                  username
                  desktopProfile
                  gpuProfile
                  ;
              };
              home-manager.users.${username} = import ./home.nix;
            }
          ];
        };
    in
    {
      nixosConfigurations = {
        nixy = mkSystem "nixy";
        maxy = mkSystem "maxy";
        ${host} = mkSystem "maxy";
      };
    };
}
