{
  description = "Reproducible, bloat-free Omarchy-inspired NixOS + Home Manager flake";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager = { url = "github:nix-community/home-manager"; inputs.nixpkgs.follows = "nixpkgs"; };
  };
  outputs = { self, nixpkgs, home-manager, ... }@inputs:
    let
      hosts.nixos = { username = "mwx"; system = "x86_64-linux"; gpuProfile = "intel-nvidia-prime"; intelBusId = "PCI:0:2:0"; nvidiaBusId = "PCI:1:0:0"; };
      mkHost = host: { username ? "mwx", system ? "x86_64-linux", gpuProfile ? "generic", intelBusId ? "PCI:0:2:0", nvidiaBusId ? "PCI:1:0:0" }:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs host username gpuProfile intelBusId nvidiaBusId; };
          modules = [ ./hosts/${host} home-manager.nixosModules.home-manager {
            home-manager = { useGlobalPkgs = true; useUserPackages = true; backupFileExtension = "backup"; extraSpecialArgs = { inherit inputs host username gpuProfile; }; users.${username} = import ./home; };
          } ];
        };
    in { nixosConfigurations = nixpkgs.lib.mapAttrs mkHost hosts; };
}
