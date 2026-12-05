# USB and Bluetooth access for LEGO SPIKE hubs and BBC micro:bit.
{ pkgs, ... }:
let
  # Rules must sort before 73-seat-late.rules for TAG+="uaccess" to work,
  # so they are installed as a package instead of services.udev.extraRules
  # (which ends up in 99-local.rules).
  classroomRules = pkgs.writeTextFile {
    name = "classroom-udev-rules";
    destination = "/etc/udev/rules.d/70-classroom.rules";
    text = ''
      # LEGO Education (SPIKE Prime/Essential, all modes incl. DFU 0694:0008)
      SUBSYSTEM=="usb", ATTR{idVendor}=="0694", MODE="0660", GROUP="plugdev", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0694", ENV{ID_MM_DEVICE_IGNORE}="1"

      # BBC micro:bit (DAPLink): WebUSB + WebHID for MakeCode / Python Editor
      SUBSYSTEM=="usb", ATTR{idVendor}=="0d28", ATTR{idProduct}=="0204", MODE="0660", GROUP="plugdev", TAG+="uaccess"
      KERNEL=="hidraw*", ATTRS{idVendor}=="0d28", ATTRS{idProduct}=="0204", MODE="0660", GROUP="plugdev", TAG+="uaccess"
      SUBSYSTEMS=="usb", ATTRS{idVendor}=="0d28", ENV{ID_MM_DEVICE_IGNORE}="1"
    '';
  };
in
{
  services.udev.packages = [ classroomRules ];

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };
  services.blueman.enable = true;   # Bluetooth tray applet for XFCE

  # Firmware patches for Broadcom BCM20702 USB dongles (e.g. ASUS BT400,
  # 0b05:17cb) -- the same file installed by hand on the Lubuntu laptop.
  hardware.firmware = [ pkgs.broadcom-bt-firmware ];
}
