#!/usr/bin/env bash
# Install a classroom laptop from the NixOS live USB (with network):
#
#   curl -fsSL https://is.gd/OLyJUg | sudo bash -s 3  # -> cdj-zele-03
#   sudo bash install.sh 3                            # same, from a saved file
#   sudo bash install.sh 8 /dev/nvme0n1               # pick the disk yourself
#
# The laptop model is detected from the BIOS. WIPES THE WHOLE DISK.
set -euo pipefail

# Everything is inside main(), which only runs on the last line: when the
# script is piped from curl and the download breaks off halfway, nothing runs.
main() {

flake="github:cdjzele/nix"
usage="usage: install.sh <laptop number 1-99> [disk]"

# Laptop number -> cdj-zele-NN (also accepts "08" or "cdj-zele-08").
nr="${1:?$usage}"
nr="${nr#cdj-zele-}"
[[ "$nr" =~ ^[0-9]{1,2}$ ]] && (( 10#$nr >= 1 )) || { echo "$usage"; exit 1; }
host=$(printf "cdj-zele-%02d" "$((10#$nr))")

# Model -> configuration in flake.nix (nixosConfigurations.<model>).
product=$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)
case "$product" in
  *"EliteBook 840 G1"*) model=hp-elitebook-840-g1 ;;
  *"ProBook 650 G5"*)   model=hp-probook-650-g5 ;;
  *"Latitude 5480"*)    model=dell-latitude-5480 ;;
  *)
    echo "Unknown laptop model: '$product'."
    echo "Add it in hardware/, flake.nix and install.sh first."
    exit 1 ;;
esac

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

echo "Laptop: $product -> $model"
echo "Name:   $host"
lsblk -o NAME,SIZE,MODEL,FSTYPE,LABEL "$disk"
read -r -p "ERASE everything on $disk and install $host? Type YES: " ok </dev/tty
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

# The name is not part of the configuration (one per model), so it is
# written here; NixOS leaves /etc/hostname alone (networking.hostName = "").
mkdir -p /mnt/etc
echo "$host" > /mnt/etc/hostname

nixos-install --flake "${flake}#${model}" --no-root-passwd \
  --option experimental-features "nix-command flakes"

echo "Done. Remove the USB stick and reboot."
}

main "$@"
