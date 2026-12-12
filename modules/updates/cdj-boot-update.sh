# Runs shortly after every start (cdj-boot-update.timer, see updates.nix):
# updates this laptop to the commit of the "release" branch on GitHub, if it
# runs another one. Right away (switch), so it is done a few minutes after
# start; what is only set at start (desktop layout) follows at the next one.
export PATH=/run/wrappers/bin:/run/current-system/sw/bin:$PATH
repo=https://github.com/cdjzele/nix
known=/var/lib/cdj-release/known      # see cdj-self-update
target=/run/cdj-release-target        # "rN" while updating (bottom bar)
# Older versions kept only the last release, in "current".
if [ -f /var/lib/cdj-release/current ] && [ ! -f "$known" ]; then
  cp /var/lib/cdj-release/current "$known"
fi

# Wait (max. 10 minutes) for the internet. Each try at most 30 s: on a
# network that is connected but does not really work, one "git ls-remote"
# could hang for a very long time (the bottom bar then showed "r8 →" until a
# restart).
rev=""
for _ in $(seq 60); do
  rev=$(timeout 30 git ls-remote "$repo" refs/heads/release 2>/dev/null | cut -f1) || true
  [ -n "$rev" ] && break
  sleep 10
done
if [ -z "$rev" ]; then
  echo "GitHub not reachable (or no release branch); no update"
  exit 0
fi
# Its release number (tag rN on GitHub, set by the Release button).
n=$(timeout 30 git ls-remote --tags "$repo" 'refs/tags/r*' 2>/dev/null \
  | awk -v r="$rev" '$1 == r { sub("refs/tags/r", "", $2); print $2 }' | sort -n | tail -1) || true
cur=$(nixos-version --configuration-revision 2>/dev/null || true)
if [ "$rev" = "$cur" ]; then
  echo "runs the release r${n:-?} (${rev:0:7})"
  if [ -n "$n" ] && ! grep -qs "^$rev $n\$" "$known"; then
    install -d -m 755 "$(dirname "$known")"
    echo "$rev $n" >> "$known"
  fi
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
echo "updating ${cur:0:7} -> ${rev:0:7} (release r${n:-?})"
echo "${n:+r$n}" > "$target"
trap 'rm -f "$target"' EXIT
say -t 15000 "Laptop wordt bijgewerkt${n:+ naar versie $n}" "Dit duurt enkele minuten. Je kan gewoon verder werken, maar zet de laptop niet uit."
if cdj-self-update switch "$rev"; then
  say -t 15000 "Laptop bijgewerkt${n:+ naar versie $n}" "Herstart de laptop wanneer het past, dan is alles bijgewerkt."
else
  say -t 15000 "Bijwerken mislukt" "Geen probleem: de laptop werkt zoals voordien en probeert het opnieuw bij de volgende start."
  exit 1
fi
