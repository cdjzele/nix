# Runs by itself on the install USB stick (see installer/iso.nix):
# waits for the network, proposes the laptop number, then runs the latest
# install.sh from GitHub.
#
# Laptop list (optional): a second USB stick (FAT or exFAT) labelled CDJ, or
# any USB stick with a file cdj-laptops.txt on it. One line per laptop:
#   <number> <serial> <model> <date>
# A laptop that is in the list gets its old number again; a new one gets the
# next free number. Without such a stick the number is simply asked.

repo_raw="https://raw.githubusercontent.com/cdjzele/nix/main"
list_name="cdj-laptops.txt"
mnt=/run/cdj-list
list=""

say() { printf '\n\e[1m%s\e[0m\n' "$*"; }
ask() { local answer; read -r -p "$1" answer </dev/tty; printf '%s' "$answer"; }

cleanup() { mountpoint -q "$mnt" && umount "$mnt"; return 0; }
trap cleanup EXIT

say "CDJ Zele laptop installer"

# --- 1. Laptop list on a USB stick ---------------------------------------------
# Only USB or removable drives, so the laptop's own disk is never touched.
# Mounted read-only to look, read-write only when used.
mkdir -p "$mnt"
udevadm settle --timeout=10 || true   # USB sticks found at start-up
usb_parts() {
  local disk tran rm
  while read -r disk tran rm; do
    [ "$tran" = usb ] || [ "$rm" = 1 ] || continue
    lsblk -nrpo NAME "$disk"    # the disk itself and its partitions
  done < <(lsblk -dnrpo NAME,TRAN,RM)
}
while read -r dev; do
  fstype=$(lsblk -no FSTYPE "$dev")
  label=$(lsblk -no LABEL "$dev")
  case "$fstype" in vfat|exfat) ;; *) continue ;; esac
  mount -o ro "$dev" "$mnt" 2>/dev/null || continue
  if [ -f "$mnt/$list_name" ] || [ "$label" = CDJ ]; then
    if mount -o remount,rw "$mnt"; then
      list="$mnt/$list_name"
      touch "$list"
      echo "Laptop list: $dev ($label)"
      break
    fi
  fi
  umount "$mnt"
done < <(usb_parts)

# --- 2. Network --------------------------------------------------------------
online() { curl -fs -o /dev/null --max-time 5 https://github.com; }

echo "Waiting for the network..."
for _ in {1..15}; do online && break; sleep 2; done
# No cable: try the Wi-Fi networks on the list stick (cdj-wifi.txt, lines
# "network name|password"; install.sh also puts them on the laptop).
if ! online && [ -n "$list" ] && [ -f "$mnt/cdj-wifi.txt" ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case "$line" in ''|'#'*) continue ;; esac
    ssid=${line%%|*}
    echo "Wi-Fi: connecting to $ssid..."
    if [ "$line" != "$ssid" ]; then
      nmcli -w 30 device wifi connect "$ssid" password "${line#*|}" </dev/null >/dev/null 2>&1 || true
    else
      nmcli -w 30 device wifi connect "$ssid" </dev/null >/dev/null 2>&1 || true
    fi
    for _ in {1..10}; do online && break 2; sleep 2; done
  done <"$mnt/cdj-wifi.txt"
fi
while ! online; do
  say "No internet. Plug in a network cable, or choose a Wi-Fi network."
  ask "Press Enter for the Wi-Fi menu (Esc there to go back)... " >/dev/null
  nmtui connect || true
  for _ in {1..10}; do online && break; sleep 2; done
done
echo "Network OK."

# Latest install script; first check that this laptop model is supported
# (before asking anything).
curl -fsSL "$repo_raw/install.sh" -o /tmp/install.sh
if ! bash /tmp/install.sh --check; then
  say "This laptop cannot be installed (see above)."
  exit 1
fi

# --- 3. Laptop number ----------------------------------------------------------
serial=$(tr -d ' \n' </sys/class/dmi/id/product_serial 2>/dev/null || true)
serial="${serial:-unknown}"
product=$(cat /sys/class/dmi/id/product_name 2>/dev/null || echo unknown)
say "This laptop: $product, serial $serial"

suggest=""
if [ -n "$list" ]; then
  known=""
  [ "$serial" != unknown ] && known=$(awk -v s="$serial" '$2 == s { print $1; exit }' "$list")
  if [ -n "$known" ]; then
    suggest="$known"
    echo "In the list: installed before as cdj-zele-$known."
  else
    max=$(awk '$1 ~ /^[0-9]+$/ && $1 + 0 > m { m = $1 + 0 } END { print m + 0 }' "$list")
    suggest=$(printf '%02d' $((max + 1)))
    echo "Not in the list yet; next free number: $suggest."
  fi
else
  echo "(No laptop list stick found: the number is not remembered.)"
fi

while true; do
  if [ -n "$suggest" ]; then
    nr=$(ask "Laptop number [Enter = $suggest]: ")
    nr="${nr:-$suggest}"
  else
    nr=$(ask "Laptop number (1-99): ")
  fi
  if ! [[ "$nr" =~ ^[0-9]{1,2}$ ]] || (( 10#$nr < 1 )); then
    echo "Type a number from 1 to 99."
    continue
  fi
  nr=$(printf '%02d' $((10#$nr)))
  if [ -n "$list" ]; then
    other=$(awk -v n="$nr" -v s="$serial" '$1 == n && $2 != s { print $2; exit }' "$list")
    if [ -n "$other" ]; then
      echo "cdj-zele-$nr is already used by the laptop with serial $other."
      [ "$(ask "Use it anyway? (y/N) ")" = y ] || continue
    fi
  fi
  break
done

# Save the number in the list right away (not after the installation), so a
# laptop installed at the same time with the same stick gets the next one.
# If the installation fails, this laptop simply gets the same number again.
if [ -n "$list" ]; then
  model=$(tr ' ' '_' <<<"$product")
  awk -v s="$serial" -v n="$nr" '!($2 == s && s != "unknown") && $1 != n' "$list" >"$list.new"
  echo "$nr $serial $model $(date +%F)" >>"$list.new"
  sort -n "$list.new" >"$list"
  rm "$list.new"
  sync
  echo "Saved in the laptop list: cdj-zele-$nr"
fi

# --- 4. Install ----------------------------------------------------------------
if ! bash /tmp/install.sh "$nr"; then
  say "Installation stopped (see above). To try again: sudo cdj-install"
  exit 1
fi

say "Done: cdj-zele-$nr. Remove the USB stick(s), then press Enter to restart."
ask "" >/dev/null
reboot
