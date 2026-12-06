{ ... }:
{
  # Language, keyboard, time zone (as on the Lubuntu reference laptop).
  time.timeZone = "Europe/Brussels";
  i18n.defaultLocale = "nl_BE.UTF-8";
  console.keyMap = "be-latin1";
  services.xserver.xkb.layout = "be";

  networking.networkmanager.enable = true;
  # NetworkManager turns ModemManager on by default; it probes serial ports
  # and disturbs the LEGO hub and micro:bit.
  networking.modemmanager.enable = false;

  services.printing.enable = true;

  # Announce the hostname on the local network, so laptops can be reached
  # as cdj-zele-08.local (e.g. ssh admin@cdj-zele-08.local) without DNS setup.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  # Google Chrome and the Broadcom Bluetooth firmware are unfree.
  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # Every laptop pulls this repository once a day and builds the configuration
  # for its model (system.autoUpgrade.flake is set per model in flake.nix).
  # The new version is activated on the next boot, so a running lesson is
  # never disturbed.
  system.autoUpgrade = {
    enable = true;
    operation = "boot";
    dates = "daily";
    randomizedDelaySec = "30min";
    allowReboot = false;
  };

  # Remote administration for the admin account (key-only).
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.PermitRootLogin = "no";
  };

  # The NixOS release this config was first installed with. Do not change it
  # when upgrading nixpkgs; it only guards stateful defaults.
  system.stateVersion = "26.11";
}
