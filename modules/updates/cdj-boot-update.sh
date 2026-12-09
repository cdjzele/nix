# Runs shortly after every start (cdj-boot-update.timer, see updates.nix):
# updates this laptop to the commit of the "release" branch on GitHub, if it
# runs another one. Right away (switch), so it is done a few minutes after
# start; what is only set at start (desktop layout) follows at the next one.
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH
repo=https://github.com/cdjzele/nix

# Wait (max. 10 minutes) for the internet.
rev=""
for _ in $(seq 60); do
  rev=$(git ls-remote "$repo" refs/heads/release 2>/dev/null | cut -f1) || true
  [ -n "$rev" ] && break
  sleep 10
done
if [ -z "$rev" ]; then
  echo "GitHub not reachable (or no release branch); no update"
  exit 0
fi
# The release number (tag rN on GitHub, set by the Release button), shown
# in the bottom bar and by --status: /var/lib/cdj-release/current holds
# "<commit> <number>" of the last release this laptop ran.
n=$(git ls-remote --tags "$repo" 'refs/tags/r*' 2>/dev/null \
  | awk -v r="$rev" '$1 == r { sub("refs/tags/r", "", $2); print $2 }' | sort -n | tail -1) || true
remember() {
  [ -n "$n" ] || return 0
  install -d -m 755 /var/lib/cdj-release
  echo "$rev $n" > /var/lib/cdj-release/current
}
cur=$(nixos-version --configuration-revision 2>/dev/null || true)
if [ "$rev" = "$cur" ]; then
  echo "runs the release ${n:-?} (${rev:0:7})"
  remember
  exit 0
fi

# A message on the pupil's screen (if logged in).
say() {
  local uid
  uid=$(id -u ninja)
  [ -S "/run/user/$uid/bus" ] || return 0
  runuser -u ninja -- env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$uid/bus" \
    notify-send -i system-software-update "$@" || true
}
echo "updating ${cur:0:7} -> ${rev:0:7} (release ${n:-?})"
say -t 15000 "Laptop wordt bijgewerkt${n:+ naar versie $n}" "Dit duurt enkele minuten. Je kan gewoon verder werken, maar zet de laptop niet uit."
if cdj-self-update switch "$rev"; then
  remember
  say -t 15000 "Laptop bijgewerkt${n:+ naar versie $n}" "Herstart de laptop wanneer het past, dan is alles bijgewerkt."
else
  say -t 15000 "Bijwerken mislukt" "Geen probleem: de laptop werkt zoals voordien en probeert het opnieuw bij de volgende start."
  exit 1
fi
