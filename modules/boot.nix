# Shared UEFI boot + disk layout for every model. install.sh creates
# a GPT disk with an EFI partition labelled BOOT and a root labelled nixos,
# so no per-machine hardware-configuration.nix is needed.
{ ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 3;     # keep a few rollback entries in the boot menu
  };
  boot.loader.efi.canTouchEfiVariables = true;

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  # Compressed swap in RAM instead of a swap partition.
  zramSwap.enable = true;

  hardware.cpu.intel.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;   # Intel Wi-Fi/Bluetooth firmware
}
