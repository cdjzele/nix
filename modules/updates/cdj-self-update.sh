# Updates THIS laptop (run as root). Used by cdj-update-all, locally and on
# the other laptops (over SSH with the update key, see updates.nix).
#   cdj-self-update status
#   cdj-self-update boot|switch|reboot <40-character GitHub commit id>
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH

mode=${1:-}
rev=${2:-}

show() {
  local full run n pending=""
  full=$(nixos-version --configuration-revision 2>/dev/null || true)
  run=${full:0:7}
  n=$(awk -v r="$full" '$1 == r { print $2 }' /var/lib/cdj-release/current 2>/dev/null || true)
  [ -n "$n" ] && run="$run (release $n)"
  if [ "$(readlink -f /run/current-system)" != "$(readlink -f /nix/var/nix/profiles/system)" ]; then
    pending=" (new version at next start)"
  fi
  echo "runs ${run:-?}$pending"
}

case "$mode" in
  status) show; exit 0 ;;
  boot|switch|reboot) ;;
  *) echo "usage: cdj-self-update status | boot|switch|reboot <commit>"; exit 2 ;;
esac
if ! [[ "$rev" =~ ^[0-9a-f]{40}$ ]]; then
  echo "invalid commit id: $rev"
  exit 2
fi

op=boot
[ "$mode" = switch ] && op=switch
if ! nixos-rebuild "$op" --flake "github:cdjzele/nix/$rev#$(cat /etc/cdj-config)" \
    >/var/log/cdj-update.log 2>&1; then
  tail -5 /var/log/cdj-update.log
  exit 1
fi
if [ "$mode" != boot ]; then
  flatpak update -y --noninteractive >/dev/null 2>&1 || true
fi
show
if [ "$mode" = reboot ]; then
  echo "restarting"
  # In a few seconds, so this answer still reaches the laptop that asked.
  systemd-run --on-active=5 systemctl reboot >/dev/null
fi
