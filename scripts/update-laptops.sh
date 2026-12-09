#!/usr/bin/env bash
# Update the classroom laptops. Run it from a PC on the same network that
# has the admin SSH key (~/.ssh/id_ed25519); works from Linux and from WSL
# on Windows. (Laptops only update by themselves to the "release", below.)
#
#   scripts/update-laptops.sh                # prepare update on all laptops found
#   scripts/update-laptops.sh 3 5 8-11       # only these laptop numbers
#   scripts/update-laptops.sh --status       # show version of each laptop
#   scripts/update-laptops.sh --switch       # apply now (nobody using them!)
#   scripts/update-laptops.sh --reboot       # prepare, then restart them
#   scripts/update-laptops.sh --wifi FILE    # add Wi-Fi networks (no update)
#
# --wifi: FILE has lines "network name|password" (as cdj-wifi.txt on the
# CDJ list stick, which new installs get automatically). Keep it off GitHub.
#
# Updating all laptops also sets the "release" branch to that version: a
# laptop updates itself to the release at every start (if it has internet),
# so laptops that were off or unreachable catch up by themselves.
#
# Default ("boot"): download and build the newest version from GitHub; the
# laptop keeps running the old version and switches at its next start. So it
# is safe during a lesson (it does use network and CPU for a few minutes).
# All laptops get exactly the same commit (the newest one on GitHub main).
set -euo pipefail

repo="https://github.com/cdjzele/nix"
mode=boot
numbers=()
wififile=""
while [ $# -gt 0 ]; do
  arg=$1; shift
  case "$arg" in
    --wifi) mode=wifi; wififile=${1:?--wifi needs a file}; shift ;;
    --status) mode=status ;;
    --switch) mode=switch ;;
    --reboot) mode=reboot ;;
    -h|--help) sed -n '2,23p' "$0"; exit 0 ;;
    *-*) for ((n = ${arg%-*}; n <= ${arg#*-}; n++)); do numbers+=("$n"); done ;;
    *) numbers+=("$arg") ;;
  esac
done
# Default: try 1-30; laptops that are off or don't exist are skipped.
all=""
[ ${#numbers[@]} -gt 0 ] || { all=yes; mapfile -t numbers < <(seq 1 30); }

# SSH: agent forwarding lets sudo on the laptop check the admin key (no
# password). Host keys are remembered per laptop name in a separate file.
if [ -z "${SSH_AUTH_SOCK:-}" ] || ! ssh-add -l >/dev/null 2>&1; then
  eval "$(ssh-agent -s)" >/dev/null
  trap 'ssh-agent -k >/dev/null' EXIT
  ssh-add -q ~/.ssh/id_ed25519
fi
known=~/.ssh/known_hosts_cdj

# Find the laptops' addresses (cdj-zele-NN.local, announced by the laptops
# themselves). WSL cannot resolve *.local names, but Windows can: then all
# names are looked up in one PowerShell call.
echo "Looking for the laptops on the network..."
declare -A addr
names=()
for n in "${numbers[@]}"; do names+=("$(printf 'cdj-zele-%02d' "$((10#$n))")"); done
for h in "${names[@]}"; do
  addr[$h]=$(getent ahostsv4 "$h.local" 2>/dev/null | awk '{ print $1; exit }') || true
done
if command -v powershell.exe >/dev/null; then
  # All names at the same time: a name that is not found takes Windows a
  # few seconds, one after the other that was more than a minute for 30.
  list=$(printf "'%s.local'," "${names[@]}")
  while read -r h ip; do
    [ -n "$ip" ] && [ -z "${addr[${h%.local}]:-}" ] && addr[${h%.local}]=$ip
  done < <(powershell.exe -NoProfile -Command "\$n = @(${list%,})
    \$t = \$n | ForEach-Object { [System.Net.Dns]::GetHostAddressesAsync(\$_) }
    try { [void][System.Threading.Tasks.Task]::WaitAll(\$t, 5000) } catch {}
    for (\$i = 0; \$i -lt \$n.Count; \$i++) {
      if (\$t[\$i].Status -eq 'RanToCompletion') {
        \$a = \$t[\$i].Result | Where-Object { \$_.AddressFamily -eq 'InterNetwork' } | Select-Object -First 1
        if (\$a) { \$n[\$i] + ' ' + \$a } } }" 2>/dev/null | tr -d '\r')
fi

# --wifi: one nmcli command per network (an existing one with the same
# name is replaced), quoted so names and passwords pass through SSH as is.
wifi_cmd=""
if [ "$mode" = wifi ]; then
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case "$line" in ''|'#'*) continue ;; esac
    ssid=${line%%|*}
    add=(sudo nmcli connection add type wifi con-name "$ssid" ifname '*' ssid "$ssid" connection.autoconnect yes)
    [ "$line" != "$ssid" ] && add+=(wifi-sec.key-mgmt wpa-psk wifi-sec.psk "${line#*|}")
    wifi_cmd+="sudo nmcli connection delete id $(printf '%q' "$ssid") >/dev/null 2>&1 || true
      $(printf '%q ' "${add[@]}") >/dev/null && echo $(printf '%q' "Wi-Fi: $ssid")
"
  done <"$wififile"
  [ -n "$wifi_cmd" ] || { echo "No networks in $wififile"; exit 1; }
fi

if [ "$mode" != status ] && [ "$mode" != wifi ]; then
  rev=$(git ls-remote "$repo" refs/heads/main | cut -f1)
  echo "Newest version on GitHub: ${rev:0:7}"
  # Updating all laptops: also make it the release, so laptops that are off
  # (or not reachable) update themselves at their next start.
  # Each release gets a number: tag rN on GitHub (as the Release button does).
  if [ -n "$all" ]; then
    root=$(cd "$(dirname "$0")/.." && pwd)
    git -C "$root" fetch -q "$repo" main   # the commit must be here to push it
    tags=$(git ls-remote --tags "$repo" 'refs/tags/r*')
    n=$(awk -v r="$rev" '$1 == r { sub("refs/tags/r", "", $2); print $2 }' <<<"$tags" | sort -n | tail -1)
    if [ -z "$n" ]; then
      last=$(sed -n 's|.*refs/tags/r\([0-9][0-9]*\)$|\1|p' <<<"$tags" | sort -n | tail -1)
      n=$(( ${last:-0} + 1 ))
      git -C "$root" push -q "$repo" "$rev:refs/tags/r$n"
    fi
    git -C "$root" push -q -f "$repo" "$rev:refs/heads/release" && echo "Release $n (${rev:0:7})"
  fi
fi

logdir=$(mktemp -d)
update_one() {
  local host ip
  host=$(printf 'cdj-zele-%02d' "$((10#$1))")
  ip=${addr[$host]:-}
  if [ -z "$ip" ]; then
    echo "$host  -        not found (off or not on this network)"
    return
  fi
  local remote
  # Shown for every mode: running version, and what starts at next boot.
  local show='full=$(nixos-version --configuration-revision 2>/dev/null); run=${full:0:7}
    n=$(awk -v r="$full" "\$1 == r { print \$2 }" /var/lib/cdj-release/current 2>/dev/null)
    [ -n "$n" ] && run="$run (release $n)"
    pending=""
    [ "$(readlink -f /run/current-system)" != "$(readlink -f /nix/var/nix/profiles/system)" ] && pending=" (new version at next start)"
    echo "runs ${run:-?}$pending"'
  case "$mode" in
    status) remote="$show" ;;
    wifi) remote="set -e
      $wifi_cmd" ;;
    *)
      local op=boot; [ "$mode" = switch ] && op=switch
      remote="set -e
        sudo nixos-rebuild $op --flake github:cdjzele/nix/$rev#\$(cat /etc/cdj-config) >/dev/null 2>/tmp/cdj-update.log \
          || { tail -5 /tmp/cdj-update.log; exit 1; }"
      [ "$mode" != boot ] && remote="$remote
        sudo flatpak update -y --noninteractive >/dev/null 2>&1 || true"
      remote="$remote
        $show"
      [ "$mode" = reboot ] && remote="$remote
        echo restarting; sudo systemctl reboot"
      ;;
  esac
  local out ok
  # Up to 3 attempts when the connection itself fails (the network from WSL
  # sometimes drops a connection attempt); then nothing ran on the laptop
  # yet, so trying again is safe.
  for _ in 1 2 3; do
    ok=yes
    out=$(ssh -n -A -o BatchMode=yes -o ConnectTimeout=8 -o LogLevel=ERROR \
      -o HostKeyAlias="$host" -o UserKnownHostsFile="$known" -o StrictHostKeyChecking=accept-new \
      "admin@$ip" "$remote" 2>&1) || ok=""
    [ -n "$ok" ] && break
    grep -q "^ssh: connect to host" <<<"$out" || break
    sleep 3
  done
  if [ -n "$ok" ]; then
    echo "$host  $ip  OK: $(echo "$out" | tail -2 | tr '\n' ' ')"
  else
    echo "$host  $ip  FAILED:"
    sed 's/^/      /' <<<"$out"
    if grep -q "REMOTE HOST IDENTIFICATION HAS CHANGED" <<<"$out"; then
      echo "      (reinstalled? then run: ssh-keygen -R $host -f $known)"
    fi
  fi
}

case "$mode" in
  status) echo "Checking laptops ${numbers[*]}..." ;;
  boot)   echo "Preparing the update; laptops switch at their next start..." ;;
  switch) echo "Applying the update NOW..." ;;
  reboot) echo "Updating, then restarting the laptops..." ;;
  wifi)   echo "Adding the Wi-Fi networks from $wififile..." ;;
esac
for n in "${numbers[@]}"; do
  update_one "$n" >"$logdir/$n" &
done
wait
for n in "${numbers[@]}"; do cat "$logdir/$n"; done | sort | grep -v "not found" || true
missing=$(for n in "${numbers[@]}"; do cat "$logdir/$n"; done | grep -c "not found" || true)
[ "$missing" -gt 0 ] && echo "($missing laptop numbers not found: off, not on this network, or not in use)"
rm -rf "$logdir"
