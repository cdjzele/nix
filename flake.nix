{
  description = "Classroom laptops: LEGO SPIKE, micro:bit, Scratch/TurboWarp on NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";
  };

  outputs = { self, nixpkgs, nix-flatpak, ... }:
    let
      lib = nixpkgs.lib;

      # lab-01 .. lab-20. Change the count here when the fleet grows.
      hostNames = map (n: "lab-${lib.fixedWidthNumber 2 n}") (lib.range 1 20);

      mkHost = name: lib.nixosSystem {
        modules = [
          nix-flatpak.nixosModules.nix-flatpak
          ./hardware/elitebook-840-g1.nix
          ./modules/base.nix
          ./modules/users.nix
          ./modules/desktop.nix
          ./modules/chrome.nix
          ./modules/robotics.nix
          { networking.hostName = name; }
        ];
      };
    in
    {
      nixosConfigurations = lib.genAttrs hostNames mkHost;
    };
}
