# Dell Latitude E5430 (Intel Ivy Bridge, 2012; 2.5" SATA hard disk, often
# 4 GB RAM). Wi-Fi is usually an Intel Centrino card (firmware included, see
# boot.nix). Some have a Broadcom card (Dell Wireless 1504/1540): those may
# need an extra driver; not added, because we have not seen one yet.
# 4 GB RAM is enough for the desktop plus one web app; zram (boot.nix)
# helps when it runs out. The hard disk makes starting slower than on the
# other models.
{ ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ehci_pci" "ahci" "usb_storage" "sd_mod" "sdhci_pci" ];
  boot.kernelModules = [ "kvm-intel" ];

  # Intel graphics video acceleration.
  hardware.graphics.enable = true;
}
