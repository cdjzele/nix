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
  # Cable: as usual (address from the router), but without a router (a
  # plain switch, e.g. at the library) the laptops pick an address
  # themselves (169.254.x.x, as Windows does). Then they reach each other
  # (and a PC) over the cable for updates, while the internet keeps going
  # through the Wi-Fi: no router means no gateway on the cable. Useful when
  # the Wi-Fi does not let devices reach each other (guest networks).
  # Two profiles, both preferred over NetworkManager's own "Wired connection
  # 1": first cdj-wired (router), and when no router answers within 45 s,
  # cdj-wired-ll (only 169.254.x.x). One profile with ipv4.link-local
  # "fallback" does not do it: when DHCP times out, NetworkManager fails the
  # whole connection and removes the 169.254 address again (tested).
  # cdj-wired is tried once per cable connection (autoconnect-retries), so
  # the cable moves on to cdj-wired-ll; plugging the cable in again (or a
  # restart) tries the router again.
  networking.networkmanager.ensureProfiles.profiles = {
    cdj-wired = {
      connection = {
        id = "cdj-wired";
        type = "ethernet";
        autoconnect-priority = "10";
        autoconnect-retries = "1";
      };
      ipv4.method = "auto";
      ipv6.method = "auto";
    };
    cdj-wired-ll = {
      connection = {
        id = "cdj-wired-ll";
        type = "ethernet";
        autoconnect-priority = "5";
      };
      ipv4.method = "link-local";
      ipv6.method = "link-local";
    };
  };

  services.printing.enable = true;
  # No automatic discovery of network printers (cups-browsed): it hung at
  # every shutdown ("A job is running for CUPS Remote Printer Discovery",
  # up to 90 s). Printers can still be added by hand.
  services.printing.browsed.enable = false;
  # Shutdown waits at most 15 s for a service that does not stop (default
  # 90 s), so a hanging service never keeps a laptop on for long.
  systemd.settings.Manager.DefaultTimeoutStopSec = "15s";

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
