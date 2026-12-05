# HP EliteBook 840 G1 (Intel Haswell, legacy BIOS boot, SATA disk).
# Shared by all laptops: disks are found by label, so no per-machine
# hardware-configuration.nix is needed. install.sh creates these labels.
{ ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";

  boot.initrd.availableKernelModules = [ "xhci_pci" "ehci_pci" "ahci" "usb_storage" "sd_mod" "sdhci_pci" ];
  boot.kernelModules = [ "kvm-intel" ];

  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";        # BIOS/MBR install on the internal disk
    configurationLimit = 5;     # keep a few rollback entries in the boot menu
  };

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };

  # Compressed swap in RAM instead of a swap partition.
  zramSwap.enable = true;

  hardware.cpu.intel.updateMicrocode = true;
  hardware.enableRedistributableFirmware = true;   # Intel 7260 Wi-Fi
}
