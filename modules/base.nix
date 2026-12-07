{ config, ... }:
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
    # Safety net during an update: when less than 5 GiB is free, Nix
    # deletes unused files from the store until 10 GiB is free.
    min-free = 5 * 1024 * 1024 * 1024;
    max-free = 10 * 1024 * 1024 * 1024;
  };
  # Old system versions: keep at most the last 3 (the same 3 as in the boot
  # menu, see boot.nix), and none older than 14 days (the running one is
  # always kept). Then the files only those versions used are deleted.
  # Weekly, or at the next start if the laptop was off at that moment.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    persistent = true;
    options = "--delete-older-than 14d";
  };
  systemd.services.nix-gc.preStart = ''
    ${config.nix.package}/bin/nix-env -p /nix/var/nix/profiles/system --delete-generations +3
  '';

  # No automatic updates: laptops are only updated when the admin runs
  # scripts/update-laptops.sh, so nothing changes during a lesson.
  system.autoUpgrade.enable = false;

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
