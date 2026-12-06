# HP ProBook 650 G5 (Intel Whiskey Lake, M.2 NVMe or SATA SSD,
# Intel Wireless-AC 9560 Wi-Fi with built-in Bluetooth).
{ ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "nvme" "usb_storage" "sd_mod" "rtsx_pci_sdmmc" ];
  boot.kernelModules = [ "kvm-intel" ];

  # Intel graphics video acceleration.
  hardware.graphics.enable = true;
}
