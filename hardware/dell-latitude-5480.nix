# Dell Latitude 5480 (Intel Skylake/Kaby Lake, M.2 SATA or NVMe SSD,
# usually Intel 8265 Wi-Fi with built-in Bluetooth).
{ ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "nvme" "usb_storage" "sd_mod" "rtsx_pci_sdmmc" ];
  boot.kernelModules = [ "kvm-intel" ];

  # Intel graphics video acceleration.
  hardware.graphics.enable = true;
}
