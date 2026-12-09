# Install USB stick: the NixOS minimal installer, plus
#  - Belgian AZERTY keyboard on the console
#  - starts installer/start.sh by itself on the first console (tty1)
# Build: see "Making the install USB stick" in docs/ADVANCED.md.
{ pkgs, lib, modulesPath, ... }:
let
  cdj-install = pkgs.writeShellApplication {
    name = "cdj-install";
    runtimeInputs = with pkgs; [ curl util-linux gawk gnugrep coreutils ];
    text = builtins.readFile ./start.sh;
  };
in
{
  imports = [ "${modulesPath}/installer/cd-dvd/installation-cd-minimal.nix" ];

  image.baseName = lib.mkForce "cdj-zele-installer";
  isoImage.appendToMenuLabel = " - CDJ Zele laptop installer";

  console.keyMap = "be-latin1";
  time.timeZone = "Europe/Brussels";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  environment.systemPackages = [ cdj-install ];

  # The installer user "nixos" is logged in automatically on every console.
  # On the first console, start the installer once; on the others (Alt+F2 ...)
  # you get a normal shell. Typing `sudo cdj-install` starts it again.
  programs.bash.interactiveShellInit = ''
    if [ "$(tty)" = /dev/tty1 ] && [ -z "''${CDJ_STARTED:-}" ]; then
      export CDJ_STARTED=1
      sudo cdj-install
    fi
  '';
}
