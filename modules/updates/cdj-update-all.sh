# Update all classroom laptops from any laptop (asks for the admin password).
#   cdj-update-all              prepare the newest version; it starts at each
#                               laptop's next start (safe during a lesson)
#   cdj-update-all --reboot     update, then restart the laptops (this one last)
#   cdj-update-all --switch     apply now, without restart (nobody using them!)
#   cdj-update-all --status     show which version each laptop runs
#   cdj-update-all 3 5 8-11     only these laptop numbers (default: 1-99)
#   cdj-update-all r3 --reboot  release r3 instead of the newest version (e.g.
#                               to go back; lasts until the laptops' next
#                               start, unless the release is r3 too)
# The other laptops are reached over SSH with the update key in
# /var/lib/cdj/fleet_key; that key can only start an update, nothing else.
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH

if [ "$(id -u)" != 0 ]; then
  if id -nG | grep -qw wheel; then
    exec sudo "$0" "$@"
  fi
  # Not an admin (e.g. the pupil account): run0 asks for the admin password.
  echo "Updating needs the administrator password."
  exec run0 "$0" "$@"
fi

mode=boot
numbers=()
target=""
for arg in "$@"; do
  case "$arg" in
    --status) mode=status ;;
    --switch) mode=switch ;;
    --reboot) mode=reboot ;;
    r[0-9]*) target=$arg ;;
    -h|--help)
      echo "cdj-update-all [--status|--switch|--reboot] [release, e.g. r3] [numbers, e.g. 3 5 8-11]"
      echo "Default: prepare the newest version on all laptops; it starts at their next start."
      exit 0 ;;
    *-*) for ((n = 10#${arg%-*}; n <= 10#${arg#*-}; n++)); do numbers+=("$n"); done ;;
    *[!0-9]*) echo "unknown option: $arg"; exit 2 ;;
    *) numbers+=("$((10#$arg))") ;;
  esac
done
[ ${#numbers[@]} -gt 0 ] || mapfile -t numbers < <(seq 1 99)

me=$(hostname)
key=/var/lib/cdj/fleet_key
rev=""
if [ "$mode" != status ]; then
  if [ -n "$target" ]; then
    rev=$(git ls-remote https://github.com/cdjzele/nix "refs/tags/$target" | cut -f1)
    [ -n "$rev" ] || { echo "Release $target not found on GitHub (or no network)."; exit 1; }
    echo "Version: release $target (${rev:0:7})"
    echo "Note: at their next start, laptops update to the release on GitHub again."
  else
    rev=$(git ls-remote https://github.com/cdjzele/nix refs/heads/main | cut -f1)
    if [ -z "$rev" ]; then
      echo "Cannot reach GitHub; check the network."
      exit 1
    fi
    echo "Newest version on GitHub: ${rev:0:7}"
  fi
fi
case "$mode" in
  status) echo "Looking for laptops (takes about 20 seconds)..." ;;
  boot)   echo "Preparing the update; laptops switch at their next start (this takes a few minutes)..." ;;
  switch) echo "Applying the update NOW..." ;;
  reboot) echo "Updating, then restarting the laptops..." ;;
esac

indent() { while IFS= read -r line; do echo "      $line"; done <<<"$1"; }

out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
one() {
  local host=$1 ip result
  ip=$(getent ahostsv4 "$host.local" | awk '{ print $1; exit }')
  [ -n "$ip" ] || return 0
  if [ ! -r "$key" ]; then
    echo "$host  $ip  SKIPPED: this laptop has no update key ($key)"
    return 0
  fi
  if result=$(ssh -n -i "$key" -o BatchMode=yes -o ConnectTimeout=5 -o LogLevel=ERROR \
      -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
      "cdjupdate@$ip" "$mode $rev" 2>&1); then
    echo "$host  $ip  OK: $(echo "$result" | tr '\n' ' ')"
  else
    echo "$host  $ip  FAILED:"
    indent "$result"
  fi
}
self=""
for n in "${numbers[@]}"; do
  host=$(printf 'cdj-zele-%02d' "$n")
  if [ "$host" = "$me" ]; then
    self=$host
    continue
  fi
  one "$host" >"$out/$n" &
done
wait
cat "$out"/* 2>/dev/null | sort
found=$(cat "$out"/* 2>/dev/null | wc -l)

# This laptop last (so a restart does not cut off the others).
if [ -n "$self" ]; then
  found=$((found + 1))
  if [ "$mode" = reboot ]; then
    echo "$self  (this laptop)  restarts in a few seconds"
  fi
  if result=$(cdj-self-update "$mode" "$rev" 2>&1); then
    echo "$self  (this laptop)  OK: $(echo "$result" | tr '\n' ' ')"
  else
    echo "$self  (this laptop)  FAILED:"
    indent "$result"
  fi
fi
echo "($found laptops found)"
