# Updating all laptops from any laptop: "cdj-update-all" (see the README).
# Each laptop accepts the update key (its private half is only on the
# laptops, in /var/lib/cdj/fleet_key, and on the CDJ list stick; never in
# this repository) for the user "cdjupdate", which can only run
# cdj-self-update: prepare/apply a given GitHub commit, show the version, or
# restart. So even a leaked key cannot do anything else.
{ pkgs, ... }:
let
  selfUpdate = pkgs.writeShellApplication {
    name = "cdj-self-update";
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
  security.sudo.extraRules = [{
    users = [ "cdjupdate" ];
    commands = [{ command = "${selfUpdate}/bin/cdj-self-update"; options = [ "NOPASSWD" ]; }];
  }];

  systemd.tmpfiles.rules = [ "d /var/lib/cdj 0700 root root -" ];
}
