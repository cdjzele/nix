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

      # Supported laptop models. install.sh detects the model from the BIOS.
      # New model: add a file in hardware/ and a line here (and in install.sh).
      models = {
        hp-elitebook-840-g1 = ./hardware/hp-elitebook-840-g1.nix;
        hp-probook-650-g5   = ./hardware/hp-probook-650-g5.nix;
        dell-latitude-5480  = ./hardware/dell-latitude-5480.nix;
        dell-latitude-e5430 = ./hardware/dell-latitude-e5430.nix;
      };

      # Laptop numbers 01..99, hostname cdj-zele-NN.
      numbers = map (n: lib.fixedWidthNumber 2 n) (lib.range 1 99);

      mkLaptop = model: nr:
        let
          host = "cdj-zele-${nr}";
          config = "${host}-${model}";   # e.g. cdj-zele-08-dell-latitude-5480
        in
        lib.nameValuePair config (lib.nixosSystem {
          modules = [
            nix-flatpak.nixosModules.nix-flatpak
            models.${model}
            ./modules/boot.nix
            ./modules/base.nix
            ./modules/users.nix
            ./modules/desktop.nix
            ./modules/chrome.nix
            ./modules/robotics.nix
            ./modules/updates.nix
            ./modules/cache.nix
            {
              # The name must be fixed here: when it is left empty, the DHCP
              # server renames the laptop after login, and then no program
              # can open a window any more (X11 access is tied to the name).
              networking.hostName = host;
              # Which configuration this laptop follows: used by
              # scripts/update-laptops.sh (nixos-rebuild --flake ...#<this>).
              environment.etc."cdj-config".text = config;
              # Git commit this system was built from, shown by
              # `nixos-version --configuration-revision`.
              system.configurationRevision = self.rev or self.dirtyRev or "unknown";
            }
          ];
        });

    in
    {
      # One configuration per laptop number and model (4 x 99). Nix only
      # evaluates the one that is asked for, so this costs nothing.
      nixosConfigurations = lib.listToAttrs
        (lib.concatMap (model: map (mkLaptop model) numbers) (lib.attrNames models))
      // {
        # The install USB stick (see installer/iso.nix).
        installer = lib.nixosSystem {
          modules = [ { nixpkgs.hostPlatform = "x86_64-linux"; } ./installer/iso.nix ];
        };
      };

      # nix build .#installer-iso  ->  result/iso/cdj-zele-installer.iso
      packages.x86_64-linux.installer-iso =
        self.nixosConfigurations.installer.config.system.build.isoImage;
    };
}
