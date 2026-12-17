# Updates THIS laptop (run as root). Used by cdj-update-all, locally and on
# the other laptops (over SSH with the update key, see updates.nix), by
# cdj-boot-update (the release at start) and by hand, e.g. to go back:
#   cdj-self-update status
#   cdj-self-update log      what the last updates did (any user, no sudo)
#   cdj-self-update info     serial number, model and install date (for the
#                            laptop list, see cdj-update-all --list)
#   cdj-self-update boot|switch|reboot <release, e.g. r3, or 40-character commit>
# Going back on one laptop lasts until its next start: then it updates to the
# release again (cdj-boot-update). To go back on all laptops, point the
# release to the older version (Release button with a version, or
# scripts/update-laptops.sh r3).
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH
repo=https://github.com/cdjzele/nix
# Release numbers seen by this laptop: "<commit> <number>" per line (the tags
# rN on GitHub). Used for the bottom bar and the status.
known=/var/lib/cdj-release/known

mode=${1:-}
rev=${2:-}

number_of() {
  awk -v r="$1" '$1 == r { n = $2 } END { if (n != "") print n }' "$known" 2>/dev/null || true
}
show() {
  local full n next nfull nn pending=""
  full=$(nixos-version --configuration-revision 2>/dev/null || true)
  n=$(number_of "$full")
  next=$(readlink -f /nix/var/nix/profiles/system)
  if [ "$(readlink -f /run/current-system)" != "$next" ]; then
    nfull=$("$next/sw/bin/nixos-version" --configuration-revision 2>/dev/null || true)
    nn=$(number_of "$nfull")
    pending=" (${nn:+r$nn }${nfull:0:7} at next start)"
  fi
  echo "runs ${n:+r$n }(${full:0:7})$pending"
}

case "$mode" in
  status) show; exit 0 ;;
  info)
    # As the installer writes it in cdj-laptops.txt; the date is when the
    # disk was formatted (the installation). The serial number needs root.
    s=$(tr -d ' \n' </sys/class/dmi/id/product_serial 2>/dev/null || true)
    p=$(tr ' ' _ </sys/class/dmi/id/product_name 2>/dev/null || echo unknown)
    b=$(stat -c %W /); [ "$b" -gt 0 ] 2>/dev/null || b=$(date +%s)
    echo "${s:-unknown} $p $(date -d "@$b" +%F)"
    exit 0 ;;
  log)
    # As any user: switch to root by itself (sudo rule in updates.nix).
    if [ "$(id -u)" != 0 ]; then
      exec sudo -n "$(readlink -f "$0")" log
    fi
    echo "== Update at start (since this start):"
    journalctl -b -u cdj-boot-update --no-pager -o short | tail -n 20
    echo "== Last update (nixos-rebuild), /var/log/cdj-update.log:"
    tail -n 20 /var/log/cdj-update.log 2>/dev/null || echo "(none yet)"
    exit 0 ;;
  boot|switch|reboot) ;;
  *) echo "usage: cdj-self-update status | log | info | boot|switch|reboot <release (e.g. r3) or commit>"; exit 2 ;;
esac
n=""
if [[ "$rev" =~ ^r([0-9]+)$ ]]; then
  n=${BASH_REMATCH[1]}
  rev=$(timeout 30 git ls-remote "$repo" "refs/tags/r$n" 2>/dev/null | cut -f1 || true)
  if [ -z "$rev" ]; then
    echo "release r$n not found on GitHub"
    exit 2
  fi
elif ! [[ "$rev" =~ ^[0-9a-f]{40}$ ]]; then
  echo "invalid version: $rev (use e.g. r3, or a 40-character commit id)"
  exit 2
else
  # Its release number, if it is a release.
  n=$(timeout 30 git ls-remote --tags "$repo" 'refs/tags/r*' 2>/dev/null \
    | awk -v r="$rev" '$1 == r { sub("refs/tags/r", "", $2); print $2 }' | sort -n | tail -1 || true)
fi

# The download cache laptop (modules/cache.nix), if it is on this network:
# first ask it, then cache.nixos.org. By address: Nix cannot resolve .local
# names itself.
cacheopt=()
if read -r cname cport 2>/dev/null </etc/cdj/cache; then
  cip=$(timeout 5 getent ahostsv4 "$cname" | awk '{ print $1; exit }' || true)
  if [ -n "$cip" ]; then
    cacheopt=(--option substituters "http://$cip:$cport https://cache.nixos.org/")
  fi
fi

op=boot
[ "$mode" = switch ] && op=switch
if ! { echo "Download cache: ${cip:-not found}"
    nixos-rebuild "$op" "${cacheopt[@]}" --flake "github:cdjzele/nix/$rev#$(cat /etc/cdj-config)"
    } >/var/log/cdj-update.log 2>&1; then
  tail -5 /var/log/cdj-update.log
  exit 1
fi
if [ -n "$n" ] && [ "$(number_of "$rev")" != "$n" ]; then
  install -d -m 755 "$(dirname "$known")"
  echo "$rev $n" >> "$known"
fi
if [ "$mode" != boot ]; then
  flatpak update -y --noninteractive >/dev/null 2>&1 || true
fi
show
if [ "$mode" = reboot ]; then
  echo "restarting"
  # In a few seconds, so this answer still reaches the laptop that asked.
  systemd-run --on-active=5 systemctl reboot >/dev/null 2>&1
fi
