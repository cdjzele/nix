# Dell Latitude 5480 (Intel Skylake/Kaby Lake, M.2 SATA or NVMe SSD,
# usually Intel 8265 Wi-Fi with built-in Bluetooth).
{ ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "nvme" "usb_storage" "sd_mod" "rtsx_pci_sdmmc" ];
  boot.kernelModules = [ "kvm-intel" ];

  # The PCIe link to the Qualcomm (ath10k) Wi-Fi card reports a stream of
  # *correctable* errors (AER = Advanced Error Reporting; the hardware fixes
  # them itself). They only flood the console, so stop reporting them.
  boot.kernelParams = [ "pci=noaer" ];

  # Intel graphics video acceleration.
  hardware.graphics.enable = true;
}
