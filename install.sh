#!/usr/bin/env bash
# Install a classroom laptop from the NixOS live USB (as root, with network):
#
#   sudo bash install.sh lab-07            # uses /dev/sda
#   sudo bash install.sh lab-07 /dev/sdb
#
# WIPES THE WHOLE DISK.
set -euo pipefail

host="${1:?usage: install.sh <hostname, e.g. lab-07> [disk]}"
disk="${2:-/dev/sda}"
flake="github:cdjzele/nix"

[[ "$host" =~ ^lab-[0-9]{2}$ ]] || { echo "hostname must look like lab-07"; exit 1; }
[ -b "$disk" ] || { echo "$disk is not a disk"; exit 1; }

lsblk "$disk"
read -r -p "ERASE everything on $disk and install $host? Type YES: " ok
[ "$ok" = "YES" ] || exit 1

# One MBR partition for the whole disk (laptops boot in legacy BIOS mode).
wipefs -a "$disk"
parted -s "$disk" mklabel msdos mkpart primary ext4 1MiB 100% set 1 boot on
part="${disk}1"; [[ "$disk" == *nvme* || "$disk" == *mmcblk* ]] && part="${disk}p1"
udevadm settle
mkfs.ext4 -F -L nixos "$part"
mount /dev/disk/by-label/nixos /mnt

nixos-install --flake "${flake}#${host}" --no-root-passwd \
  --option experimental-features "nix-command flakes"

echo "Done. Remove the USB stick and reboot."
