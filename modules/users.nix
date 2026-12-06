{ config, lib, ... }:
let
  # Replace with the output of:  mkpasswd -m yescrypt
  adminHash = "$y$j9T$kDuUuZ.IDexUhbCDxtf5G.$ZPgeTYusimmgxqRr8OHySx.PbrMFhHfdTjg/Cz.jG6.";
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
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ5I9ySX33CefqVT4+klPwSxTJrAO7u9yaWFpOxC/B4U peter@STS-MINI-PC"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL84uox+Oii23sn5kU9it3A9zjdOlynj4NqeP6rtTlS4 pvandroid"
    ];
  };

  # sudo without a password when logged in over SSH with agent forwarding
  # (ssh -A) and the admin's SSH key in the agent: checked against
  # /etc/ssh/authorized_keys.d/admin (managed by NixOS, not writable by
  # users). Allows remote maintenance; the password keeps working as before.
  security.pam.sshAgentAuth.enable = true;
  security.pam.services.sudo.sshAgentAuth = true;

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
