{
  description = "Reproducible, bloat-free Omarchy-inspired NixOS + Home Manager flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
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
      # ========================================================================
      # Machine Roster — edit `nixos` in-place for a quick single-PC deploy, OR
      # add a new `<hostname>` entry + `hosts/<hostname>/` for multi-PC setups!
      #
      # Supported `gpuProfile` modes:
      #   - "intel-nvidia-prime" : Hybrid Intel + NVIDIA PRIME offload laptop
      #   - "intel"              : Intel integrated / Arc GPU (VA-API iHD)
      #   - "amd"                : AMD Radeon GPU / Ryzen APU (amdgpu + RADV)
      #   - "nvidia"             : Standalone NVIDIA desktop GPU
      #   - "generic"            : Universal KMS/Mesa (any laptop, desktop, VM)
      # ========================================================================
      hosts = {
        nixos = {
          username = "mwx";
          system = "x86_64-linux";
          gpuProfile = "intel-nvidia-prime";
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
        };

        # Example second machine (uncomment after creating `hosts/desktop/`):
        # desktop = {
        #   username = "mwx";
        #   system = "x86_64-linux";
        #   gpuProfile = "amd";
        # };
      };

      mkHost =
        host:
        {
          username ? "mwx",
          system ? "x86_64-linux",
          gpuProfile ? "generic",
          intelBusId ? "PCI:0:2:0",
          nvidiaBusId ? "PCI:1:0:0",
        }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = {
            inherit
              inputs
              host
              username
              gpuProfile
              intelBusId
              nvidiaBusId
              ;
          };
          modules = [
            ./hosts/${host}

            home-manager.nixosModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "backup";
              home-manager.extraSpecialArgs = {
                inherit
                  inputs
                  host
                  username
                  gpuProfile
                  ;
              };
              home-manager.users.${username} = import ./home;
            }
          ];
        };
    in
    {
      nixosConfigurations = nixpkgs.lib.mapAttrs mkHost hosts;
    };
}
