{
  description = "Classroom laptops: LEGO SPIKE, micro:bit, Scratch/TurboWarp on NixOS";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # "refs/tags/": the repo also has a *branch* called v0.8.0 (different
    # commit); a plain "v0.8.0" makes Nix pick the branch.
    nix-flatpak.url = "github:gmodena/nix-flatpak?ref=refs/tags/v0.8.0";
  };

  outputs = { self, nixpkgs, nix-flatpak, ... }:
    let
      lib = nixpkgs.lib;

      # One configuration per laptop model. install.sh detects the model from
      # the BIOS and installs the matching one; the laptop's own name
      # (cdj-zele-NN) lives in /etc/hostname, not here.
      # New model: add a file in hardware/ and a line here (and in install.sh).
      models = {
        hp-elitebook-840-g1 = ./hardware/hp-elitebook-840-g1.nix;
        hp-probook-650-g5   = ./hardware/hp-probook-650-g5.nix;
        dell-latitude-5480  = ./hardware/dell-latitude-5480.nix;
      };

      mkModel = model: hardware: lib.nixosSystem {
        modules = [
          nix-flatpak.nixosModules.nix-flatpak
          hardware
          ./modules/boot.nix
          ./modules/base.nix
          ./modules/users.nix
          ./modules/desktop.nix
          ./modules/chrome.nix
          ./modules/robotics.nix
          {
            # Empty: NixOS leaves /etc/hostname alone, install.sh writes it.
            networking.hostName = "";
            system.name = model;   # shown in the boot menu instead of "unnamed"
            # Which configuration this laptop follows (used by auto-upgrade
            # and handy for `nixos-rebuild --flake ...#$(cat /etc/cdj-model)`).
            environment.etc."cdj-model".text = model;
            system.autoUpgrade.flake = "github:cdjzele/nix#${model}";
          }
        ];
      };

    in
    {
      nixosConfigurations = lib.mapAttrs mkModel models;
    };
}
