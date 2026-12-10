#!/usr/bin/env bash
# Install a classroom laptop from the NixOS live USB (with network):
#
#   curl -fsSL https://is.gd/OLyJUg | sudo bash -s 3  # -> cdj-zele-03
#   sudo bash install.sh 3                            # same, from a saved file
#   sudo bash install.sh 8 /dev/nvme0n1               # pick the disk yourself
#   bash install.sh --check                           # only check model + UEFI
#
# The laptop model is detected from the BIOS (for testing in a virtual
# machine: CDJ_MODEL=dell-latitude-5480). WIPES THE WHOLE DISK.
set -euo pipefail

# Everything is inside main(), which only runs on the last line: when the
# script is piped from curl and the download breaks off halfway, nothing runs.
main() {

# The release (the version all laptops run, see docs/ADVANCED.md), so a new
# laptop matches the others and shows its release number. CDJ_REF=main (or a
# commit) installs another version, e.g. for testing.
ref=${CDJ_REF:-release}
# Look up its commit and release number (tag rN) now, so the new laptop
# writes its number down (as cdj-self-update does) and shows "cdj-zele-NN
# rN" from the first start, also without internet. Without this it showed
# "test" until the first update check. Plain curl (the stick has no git):
# GitHub's list of branches and tags.
refs=$(curl -fsSL --max-time 30 "https://github.com/cdjzele/nix.git/info/refs?service=git-upload-pack" \
  | grep -ao '[0-9a-f]\{40\} refs/[A-Za-z0-9._/-]*' || true)
if [[ "$ref" =~ ^[0-9a-f]{40}$ ]]; then
  rev=$ref
else
  rev=$(awk -v r="$ref" '$2 == "refs/heads/" r || $2 == "refs/tags/" r { print $1; exit }' <<<"$refs")
fi
relnr=""
if [ -n "$rev" ]; then
  relnr=$(awk -v r="$rev" '$1 == r && $2 ~ /^refs\/tags\/r[0-9]+$/ { sub("refs/tags/r", "", $2); print $2 }' <<<"$refs" \
    | sort -n | tail -1)
  ref=$rev   # install exactly that commit, even if the release moves meanwhile
fi
flake="github:cdjzele/nix/$ref"
usage="usage: install.sh <laptop number 1-99> [disk]"

# Model -> configuration cdj-zele-NN-<model> in flake.nix.
product=$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)
case "${CDJ_MODEL:-$product}" in
  *"EliteBook 840 G1"*|hp-elitebook-840-g1) model=hp-elitebook-840-g1 ;;
  *"ProBook 650 G5"*|hp-probook-650-g5)     model=hp-probook-650-g5 ;;
  *"Latitude 5480"*|dell-latitude-5480)     model=dell-latitude-5480 ;;
  *"Latitude E5430"*|dell-latitude-e5430)   model=dell-latitude-e5430 ;;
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

if [ "${1:-}" = --check ]; then
  echo "Model: $model"
  exit 0
fi

# Laptop number -> cdj-zele-NN (also accepts "08" or "cdj-zele-08").
nr="${1:?$usage}"
nr="${nr#cdj-zele-}"
[[ "$nr" =~ ^[0-9]{1,2}$ ]] && (( 10#$nr >= 1 )) || { echo "$usage"; exit 1; }
host=$(printf "cdj-zele-%02d" "$((10#$nr))")

# The CDJ list stick (mounted by the install stick's start script): save
# this laptop's number on it, copy the two files needed later, then unmount
# it, so it can be moved to the next laptop right away instead of after the
# whole installation. Unmounting writes everything to the stick.
# Saving here too, because install sticks made before 8 Dec 2026 only save
# the number after the installation (newer ones save it before calling this
# script; then the line is already there). Those old sticks then write to an
# empty stand-in file instead (in RAM), so they do not fail at the end.
listdir=$(mktemp -d)
list=/run/cdj-list/cdj-laptops.txt
if mountpoint -q /run/cdj-list; then
  if [ -f "$list" ]; then
    serial=$(tr -d ' \n' </sys/class/dmi/id/product_serial 2>/dev/null || true)
    serial=${serial:-unknown}
    if ! awk -v s="$serial" -v n="${host#cdj-zele-}" '$1 == n && $2 == s { f = 1 } END { exit !f }' "$list"; then
      awk -v s="$serial" -v n="${host#cdj-zele-}" '!($2 == s && s != "unknown") && $1 != n' "$list" >"$listdir/list"
      echo "${host#cdj-zele-} $serial $(tr ' ' '_' <<<"$product") $(date +%F)" >>"$listdir/list"
      sort -n "$listdir/list" >"$list"
      echo "Saved in the laptop list: $host"
    fi
  fi
  for f in cdj-fleet-key cdj-wifi.txt; do
    if [ -f "/run/cdj-list/$f" ]; then cp "/run/cdj-list/$f" "$listdir/"; fi
  done
  if umount /run/cdj-list; then
    touch "$list"   # the stand-in for old install sticks (see above)
    printf '\n\e[1m%s\e[0m\n' "The CDJ stick can be removed now (use it for the next laptop)."
  fi
fi

# Default disk: the only internal (non-removable) disk.
if [ -n "${2:-}" ]; then
  disk="$2"
else
  # Internal disks only: not over USB (some USB sticks claim to be not
  # removable, so RM alone is not enough), no virtual disks (zram, loop).
  mapfile -t disks < <(lsblk -dpnr -o NAME,TYPE,RM,TRAN \
    | awk '$2 == "disk" && $3 == 0 && $4 != "usb" && $1 !~ /zram|loop/ { print $1 }')
  if [ "${#disks[@]}" -ne 1 ]; then
    echo "Found ${#disks[@]} internal disks (${disks[*]:-none}); cannot choose."
    lsblk -dpo NAME,SIZE,TYPE,TRAN,RM,MODEL
    echo "Run again with the disk to erase as 2nd argument, e.g.: sudo bash install.sh $nr /dev/nvme0n1"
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

nixos-install --flake "${flake}#${host}-${model}" --no-root-passwd \
  --option experimental-features "nix-command flakes"

# Its release number, for the bottom bar (see above and cdj-self-update).
if [ -n "$relnr" ]; then
  install -D -m 644 /dev/null /mnt/var/lib/cdj-release/known
  echo "$rev $relnr" >/mnt/var/lib/cdj-release/known
  echo "Release: r$relnr"
fi

# Update key (for cdj-update-all), if the CDJ list stick has it; never
# stored in the repository.
key=$listdir/cdj-fleet-key
if [ -f "$key" ]; then
  install -D -m 600 "$key" /mnt/var/lib/cdj/fleet_key
  echo "Update key installed."
fi

# Wi-Fi networks (e.g. the library's), if the CDJ list stick has a file
# cdj-wifi.txt with lines "network name|password" (open network: no "|").
# Not in the repository: GitHub is public.
wifi=$listdir/cdj-wifi.txt
if [ -f "$wifi" ]; then
  i=0
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}                       # file edited on Windows
    case "$line" in ''|'#'*) continue ;; esac
    ssid=${line%%|*} psk=${line#*|}
    ssid=${ssid//\\/\\\\} psk=${psk//\\/\\\\}   # "\" is special in these files
    i=$((i + 1))
    f=/mnt/etc/NetworkManager/system-connections/cdj-wifi-$i.nmconnection
    install -D -m 600 /dev/null "$f"
    printf '[connection]\nid=%s\ntype=wifi\nautoconnect=true\n\n[wifi]\nmode=infrastructure\nssid=%s\n\n' \
      "$ssid" "$ssid" >"$f"
    if [[ "$line" == *"|"* ]]; then
      printf '[wifi-security]\nkey-mgmt=wpa-psk\npsk=%s\n\n' "$psk" >>"$f"
    fi
    printf '[ipv4]\nmethod=auto\n\n[ipv6]\nmethod=auto\n' >>"$f"
    echo "Wi-Fi network added: $ssid"
  done <"$wifi"
fi

echo "Done. Remove the USB stick and reboot."
}

main "$@"
