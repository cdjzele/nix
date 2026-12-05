# HP EliteBook 840 G1 (Intel Haswell, SATA disk, Intel 7260 Wi-Fi).
# Its built-in Bluetooth is absent/disabled; an ASUS BT400 USB dongle is
# used instead (firmware in modules/robotics.nix).
{ ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ehci_pci" "ahci" "usb_storage" "sd_mod" "sdhci_pci" ];
  boot.kernelModules = [ "kvm-intel" ];
}
