{
  description = "Classroom laptops: LEGO SPIKE, micro:bit, Scratch/TurboWarp on NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=v0.8.0";
  };

  outputs = { self, nixpkgs, nix-flatpak, ... }:
    let
      lib = nixpkgs.lib;

      hp   = ./hardware/hp-elitebook-840-g1.nix;
      dell = ./hardware/dell-latitude-5480.nix;

      # Laptop number -> model. Hostnames become cdj-zele-01, cdj-zele-02, ...
      # Add a laptop by adding a line.
      laptops = {
        "01" = hp;
        "02" = hp;
        "03" = hp;
        "04" = hp;
        "05" = hp;
        "06" = dell;
        "07" = dell;
        "08" = dell;
        "09" = dell;
        "10" = dell;
        "11" = dell;
      };

      mkHost = hardware: name: lib.nixosSystem {
        modules = [
          nix-flatpak.nixosModules.nix-flatpak
          hardware
          ./modules/boot.nix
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
      nixosConfigurations = lib.mapAttrs'
        (nr: hardware: lib.nameValuePair "cdj-zele-${nr}" (mkHost hardware "cdj-zele-${nr}"))
        laptops;
    };
}
