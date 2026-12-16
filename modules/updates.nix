# Updating all laptops from any laptop: "cdj-update-all" (see docs/ADVANCED.md).
# Each laptop accepts the update key (its private half is only on the
# laptops, in /var/lib/cdj/fleet_key, and on the CDJ list stick; never in
# this repository) for the user "cdjupdate", which can only run
# cdj-self-update: prepare/apply a given GitHub commit, show the version, or
# restart. So even a leaked key cannot do anything else.
{ pkgs, ... }:
let
  selfUpdate = pkgs.writeShellApplication {
    name = "cdj-self-update";
    runtimeInputs = [ pkgs.git pkgs.gawk pkgs.coreutils ];
    text = builtins.readFile ./updates/cdj-self-update.sh;
  };
  updateAll = pkgs.writeShellApplication {
    name = "cdj-update-all";
    runtimeInputs = [ selfUpdate pkgs.git pkgs.openssh ];
    text = builtins.readFile ./updates/cdj-update-all.sh;
  };
  # Runs for every SSH login with the update key: only "<mode> <commit>".
  receive = pkgs.writeShellScript "cdj-update-receive" ''
    read -r mode rev _ <<<"''${SSH_ORIGINAL_COMMAND:-}"
    exec /run/wrappers/bin/sudo -n ${selfUpdate}/bin/cdj-self-update "$mode" "''${rev:-}"
  '';
  # At every start: update to the commit of the "release" branch on GitHub
  # if this laptop runs another one. Moving that branch is the decision to
  # update (scripts/update-laptops.sh, or the "Release" button on GitHub,
  # see .github/workflows/release.yml); laptops then only need internet,
  # not to be reachable from a PC (guest Wi-Fi blocks that).
  bootUpdate = pkgs.writeShellApplication {
    name = "cdj-boot-update";
    runtimeInputs = [ selfUpdate pkgs.git pkgs.util-linux pkgs.libnotify pkgs.coreutils ];
    text = builtins.readFile ./updates/cdj-boot-update.sh;
  };
  fleetKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDTMJ2yfJflQuD2mFsjOiMSBedzVany0faahk+jgZ6i+ cdj-fleet";
in
{
  environment.systemPackages = [ selfUpdate updateAll ];

  users.groups.cdjupdate = { };
  users.users.cdjupdate = {
    isSystemUser = true;
    group = "cdjupdate";
    shell = pkgs.bashInteractive;   # needed to run the forced command
    openssh.authorizedKeys.keys = [ ''restrict,command="${receive}" ${fleetKey}'' ];
  };
  security.sudo.extraRules = [
    {
      users = [ "cdjupdate" ];
      commands = [{ command = "${selfUpdate}/bin/cdj-self-update"; options = [ "NOPASSWD" ]; }];
    }
    # "cdj-self-update log" for everyone, also the pupil account (which has
    # no password, so sudo asked for one that does not exist). It only
    # shows logs; the system log needs root.
    {
      groups = [ "users" ];
      commands = [{ command = "${selfUpdate}/bin/cdj-self-update log"; options = [ "NOPASSWD" ]; }];
    }
  ];

  systemd.tmpfiles.rules = [ "d /var/lib/cdj 0700 root root -" ];

  # Shortly after start (not during it: the update may restart services).
  systemd.timers.cdj-boot-update = {
    wantedBy = [ "timers.target" ];
    timerConfig.OnBootSec = "30s";
  };
  systemd.services.cdj-boot-update = {
    description = "Update to the release on GitHub";
    serviceConfig.Type = "oneshot";
    # The update itself must not stop this service halfway.
    restartIfChanged = false;
    script = "${bootUpdate}/bin/cdj-boot-update";
  };
}
