#!/usr/bin/env bash
# Install a classroom laptop from the NixOS live USB (with network):
#
#   sudo bash install.sh cdj-zele-03          # picks the internal disk
#   sudo bash install.sh cdj-zele-08 /dev/nvme0n1
#
# WIPES THE WHOLE DISK.
set -euo pipefail

host="${1:?usage: install.sh <hostname, e.g. cdj-zele-03> [disk]}"
flake="github:cdjzele/nix"

[[ "$host" =~ ^cdj-zele-[0-9]{2}$ ]] || { echo "hostname must look like cdj-zele-03"; exit 1; }

if [ ! -d /sys/firmware/efi ]; then
  echo "The USB stick was started in legacy BIOS mode."
  echo "Reboot and pick the UEFI entry for the USB stick in the boot menu."
  exit 1
fi

# Default disk: the only internal (non-removable) disk.
if [ -n "${2:-}" ]; then
  disk="$2"
else
  mapfile -t disks < <(lsblk -dpno NAME,RM,TYPE | awk '$2==0 && $3=="disk" {print $1}')
  if [ "${#disks[@]}" -ne 1 ]; then
    echo "Found ${#disks[@]} internal disks (${disks[*]:-none}); pass one as 2nd argument."
    exit 1
  fi
  disk="${disks[0]}"
fi
[ -b "$disk" ] || { echo "$disk is not a disk"; exit 1; }

lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "$disk"
read -r -p "ERASE everything on $disk and install $host? Type YES: " ok
[ "$ok" = "YES" ] || exit 1

# GPT: 512 MiB EFI system partition + the rest for NixOS.
p=""; [[ "$disk" == *nvme* || "$disk" == *mmcblk* ]] && p="p"
wipefs -a "$disk"
parted -s "$disk" -- mklabel gpt \
  mkpart BOOT fat32 1MiB 513MiB set 1 esp on \
  mkpart nixos ext4 513MiB 100%
udevadm settle
mkfs.fat -F 32 -n BOOT "${disk}${p}1"
mkfs.ext4 -F -L nixos "${disk}${p}2"
udevadm settle

mount /dev/disk/by-label/nixos /mnt
mkdir -p /mnt/boot
mount -o umask=077 /dev/disk/by-label/BOOT /mnt/boot

nixos-install --flake "${flake}#${host}" --no-root-passwd \
  --option experimental-features "nix-command flakes"

echo "Done. Remove the USB stick and reboot."
