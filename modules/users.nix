{ config, lib, ... }:
let
  # Replace with the output of:  mkpasswd -m yescrypt
  adminHash = "REPLACE-ME";
in
{
  # Accounts are defined only here; passwd changes on a laptop do not persist.
  users.mutableUsers = false;

  users.groups.plugdev = { };

  # Administrator: sudo and SSH. Log in as "admin" after logging out the pupil.
  users.users.admin = {
    isNormalUser = true;
    description = "Administrator";
    extraGroups = [ "wheel" "networkmanager" "dialout" "plugdev" ];
    hashedPassword = adminHash;
    openssh.authorizedKeys.keys = [
      # "ssh-ed25519 AAAA... admin@pc"
    ];
  };

  # Pupil account: logs in automatically, no password, no admin rights.
  users.users.ninja = {
    isNormalUser = true;
    description = "Ninja";
    extraGroups = [ "networkmanager" "dialout" "plugdev" ];
    hashedPassword = "";
  };

  assertions = [{
    assertion = adminHash != "REPLACE-ME";
    message = "Set adminHash in modules/users.nix (mkpasswd -m yescrypt) before installing.";
  }];
}
