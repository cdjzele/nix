# AGENTS.md: working on this repository

Guidance for developers and AI coding agents. The user-facing docs are
[README.md](README.md) (short, everyday use) and
[docs/ADVANCED.md](docs/ADVANCED.md) (all details). Keep the README short:
new details go to docs/ADVANCED.md, background for developers goes here.

## What this is

A NixOS flake for the CoderDojo Zele classroom laptops (children aged about
7–16). One configuration per laptop number and model:
`nixosConfigurations.cdj-zele-NN-<model>` (NN = 01–99), models
`hp-elitebook-840-g1` (128 GB SSD, 1366x768), `hp-probook-650-g5`,
`dell-latitude-5480` (1920x1080), `dell-latitude-e5430` (2012, hard disk,
4 GB RAM, usually 1366x768). Hostname `cdj-zele-NN`; `/etc/cdj-config`
on each laptop holds its configuration name.

- Pupil account `ninja`: auto-login (LightDM), no password, no sudo.
- Admin account `admin`: sudo, SSH with key only.
- LXQt desktop with xfwm4, Dutch (nl_BE), Belgian AZERTY keyboard.
- Google Chrome with policies (`modules/chrome.nix`); web apps
  force-installed (`modules/web-apps.nix`); extra "site apps" (Snap!, MakeCode
  Arcade, MicroBlocks) open as `--app=URL` windows (`siteApps` in
  `modules/desktop.nix`).
- TurboWarp via Flatpak (nix-flatpak), Zed editor (AI off).
- LEGO SPIKE / micro:bit USB and Bluetooth (`modules/robotics.nix`).

## Repository layout

```
flake.nix                      models, nixosConfigurations, installer-iso
hardware/<model>.nix           per-model kernel modules / firmware
modules/base.nix               locale, network (NetworkManager, cable profiles), nix gc, avahi, ssh
modules/boot.nix               systemd-boot (3 generations kept)
modules/users.nix              admin + ninja
modules/desktop.nix            LXQt, panel, desktop icons, fullscreen web apps, session start
modules/desktop-layout.sh      computes pcmanfm-qt margins/icon positions from the screen size
modules/site-settings.py       presets localStorage (Snap!/MicroBlocks language, zoom) in Chrome's LevelDB
modules/chrome.nix             Chrome wrapper flags + managed policies
modules/web-apps.nix           the force-installed web apps (id, name, url)
modules/robotics.nix           udev rules, Bluetooth, firmware
modules/updates.nix            cdj-update-all, cdj-self-update, cdj-boot-update (release at start)
modules/updates/*.sh           their scripts (writeShellApplication: shellchecked at build)
modules/cache.nix              download cache: cdj-zele-07 proxies cache.nixos.org (nginx), all laptops try it first
scripts/update-laptops.sh      admin script, run from a PC (Linux/WSL)
scripts/make-wallpaper.py      makes assets/wallpaper.png
install.sh                     installs one laptop (run by the installer, or by hand)
installer/iso.nix, start.sh    the custom install ISO and its start script
.github/workflows/release.yml  the "Release" button
.github/workflows/update-nixpkgs.yml  weekly security updates: flake.lock pull request
assets/                        wallpaper, app icons (named by Chrome app id or site key)
```

## Working rules

- **Language:** code comments, docs and commit messages in simple English
  (the maintainer is Dutch-speaking; explain abbreviations). Text the
  children see on screen is in Dutch.
- **Comments explain why**, especially for workarounds: what went wrong
  without it, and how it was tested. Keep them in that style.
- **After each completed change:** build-check, then commit and push to
  `main`. Pushing to `main` does not reach the laptops; only a release does
  (below).
- **Never move the `release` branch or create `r*` tags yourself** unless the
  maintainer explicitly asks: that decides when all laptops update. The
  maintainer presses the Release button.
- **Never commit secrets.** The repository is public. In particular:
  - the private update key (`cdj-fleet-key`; only on the laptops in
    `/var/lib/cdj/fleet_key` and on the CDJ list stick);
  - the Wi-Fi password (`cdj-wifi.txt`, only on the CDJ list stick);
  - any API keys (only on the stick, with a spending limit);
  - GitHub tokens never go on sticks or laptops.
  The admin password *hash* in `modules/users.nix` is fine.
- Updates are always decided by the maintainer: no automatic updates from
  `main`, no timers that follow `main`.

## Building (checking a change)

New files must be `git add`ed first, or the flake does not see them. Without
Nix on the host, use Docker with a cache volume:

```
docker run --rm -v cdjnix:/nix -v "$PWD":/src:ro nixos/nix sh -c '
  git config --global --add safe.directory /src; cd /src
  nix --extra-experimental-features "nix-command flakes" build --no-link --print-out-paths \
    ".#nixosConfigurations.cdj-zele-11-hp-elitebook-840-g1.config.system.build.toplevel"'
```

Build one configuration of the model a change affects (all share the
modules). Shell scripts in `writeShellApplication` are shellchecked during
the build. `scripts/update-laptops.sh` is not part of the build: check it
with `shellcheck` (e.g. `docker run --rm -v "$PWD":/m:ro koalaman/shellcheck:stable -e SC2016,SC2001 /m/scripts/update-laptops.sh`).

## How updates work

1. **Release (normal way):** the `release` branch is the version the laptops
   should run. `cdj-boot-update.timer` runs 30 s after boot: `git ls-remote`
   the release, and if it differs from `nixos-version
   --configuration-revision`, `cdj-self-update switch <commit>` (live, with
   Dutch notifications for the pupil). It only needs internet. The Release
   workflow tags each new release `rN` (next number) and moves `release`;
   with a `version` input (e.g. `r3`) it moves `release` back to that tag.
   `cdj-self-update` accepts `rN` or a commit and appends `<commit> <N>` to
   `/var/lib/cdj-release/known`; the bottom bar shows `cdj-zele-NN rN` from
   that (no commit ids on screen), `→ rN` while updating (from
   `/run/cdj-release-target`), `↻` when a restart is needed (the next boot has a newer system, or the
   system was switched live: old kernel and open programs until a restart).
   The service has `restartIfChanged = false` (the switch must not kill it).
   GitHub lookups (`git ls-remote`) have `timeout 30`: without it one call
   could hang on a half-working network, leaving the bar on `→`.
   `cdj-self-update log` shows what the updates did.
   New installs (`install.sh`) take the release too (`CDJ_REF` overrides),
   pinned to its commit, and write its number to `known` (curl on GitHub's
   `info/refs`: the stick has no git).
   A version that is not a release shows as `cdj-zele-NN test`.
   The release always wins: a laptop moved to another version by hand
   returns to the release at its next start.
2. **`scripts/update-laptops.sh`** from a PC with the admin SSH key: finds
   laptops via mDNS (`.local`; on WSL through PowerShell, in parallel), SSH
   with agent forwarding, runs `sudo cdj-self-update <mode> <commit>` for the
   newest `main` (or a release `rN`). Without laptop numbers it also sets
   the release (and tag). `--wifi FILE`
   adds NetworkManager Wi-Fi profiles.
3. **`cdj-update-all`** on a laptop: the same over SSH with the restricted
   update key (forced command `cdj-self-update`).

Security updates: the weekly *Update nixpkgs* workflow opens a pull
request that moves `flake.lock` (only when it builds); the maintainer merges
it and presses Release. Chrome comes from nixpkgs, so it is only updated
this way (it never updates itself on NixOS).

## Testing on real laptops

The maintainer has laptops on the home network (192.168.0.x) and allows
testing on them (the Dell may be wiped for install tests). SSH as `admin`
with the maintainer's key and agent forwarding (`ssh -A`; sudo works through
the agent). Useful patterns:

- Run something in the pupil's X session: read the environment of
  `lxqt-panel` (`/proc/<pid>/environ`) and run the command as `ninja` with
  it. Screenshot: `import -window root` (imagemagick via `nix build
  nixpkgs#imagemagick`). `xdotool` is not installed: get it the same way.
- Long jobs on a laptop (rebuilds, network changes that may drop SSH):
  `sudo systemd-run --unit X --collect --setenv=PATH=/run/wrappers/bin:/run/current-system/sw/bin sh -c '...'`,
  then poll a log file.
- Try a commit on one laptop without a release:
  `sudo nixos-rebuild switch --flake github:cdjzele/nix/<commit>#$(cat /etc/cdj-config)`.
- Many settings are only applied at boot (the `cdj-ninja-lxqt` service:
  panel, desktop layout, LXQt config) or at login (session start script).
  `systemctl restart display-manager` re-runs both.

## Pitfalls we ran into (keep these in mind)

**Chrome**
- Chrome installs policy web apps only while it runs. `--app-id` of an app
  that is not installed yet opens nothing, and Chrome then quits, which
  cancels the pending installs. So launchers go through `cdj-webapp`: if the
  app's `Manifest Resources/<id>` folder exists use `--app-id`, else
  `--app=URL`.
- Chrome app ids cannot be computed from the URL (tried); read them from a
  laptop.
- Chrome rewrites its own `chrome-<id>-Default.desktop` launchers at start:
  our desktop files use our own names, and `create_desktop_shortcut=false`.
- Window classes: installed web apps `crx_<id>`; `--app=URL` windows the
  host plus path (`vikid.be`, `snap.berkeley.edu__snap_snap.html`); normal
  browser windows `google-chrome`. The fullscreen rule (devilspie2) takes
  every `Google-chrome` class window whose instance is not `google-chrome`.
  devilspie2 functions: `get_window_class()` (class),
  `get_class_instance_name()` (instance).
- Fullscreen: maximize at once, then press F11 when the window has focus
  (setting fullscreen through the window manager confuses Chrome's F11).
- localStorage presets (site-settings.py): LevelDB in `Default/Local
  Storage/leveldb`, key `_<origin>\0\x01<name>`, value `\x01<value>`
  (Latin-1), plus `META:<origin>` (protobuf: last modified, size) and
  `VERSION=1`. Only write while Chrome is not running; only add missing keys.

**NetworkManager**
- Keyfiles want enum values as numbers (`link-local = "4"`, not
  `"fallback"`); a word is silently ignored.
- `ipv4.link-local=fallback` does not survive a DHCP timeout: NetworkManager
  fails the whole connection and removes the 169.254 address. Hence two
  profiles: `cdj-wired` (DHCP, `autoconnect-retries=1`) and `cdj-wired-ll`
  (link-local only, lower priority).
- Keyfiles: a backslash in a value must be written as `\\`.
- mDNS (`getent ahostsv4 x.local`) returns one address per laptop, which may
  be the Wi-Fi one when both cable and Wi-Fi are up.

**LXQt and desktop**
- lxqt-panel's Nix wrapper puts the package's own `panel.conf` before
  `/etc/xdg`: the pupil's `~/.config/lxqt/*.conf` are copied at every boot
  instead (marked with `__userfile__=true`).
- pcmanfm-qt icon grid: cell 108 px wide (+ margins), 136 px high for 64 px
  icons (icon + 72); `desktop-layout.sh` models its row-height logic
  (measured on a Dell). Small screens (< 900 px high) use 48 px icons, a
  36 px panel, smaller fonts and the normal xfwm4 theme.
- Power button: a global shortcut `XF86PowerOff` → `lxqt-leave --shutdown`
  (only the Ja/Nee question). The power manager's `powerKeyAction=-1`
  (nothing; 6 would be the Leave window, see `LXQt::Power::Action`), and
  logind `HandlePowerKey=ignore`: LXQt's inhibitor on the key is not always
  there (e.g. power manager restarted), and then logind shuts down at once.
  logind settings only apply after a reboot (not restarted on switch).
  Simulated keys (`xdotool key XF86PowerOff`) only reach X, not logind.
- The pupil's shortcuts file can hold LXQt's own older power key entry
  next to ours (two actions on one key: the button did nothing on some
  laptops); the setup removes all `[XF86PowerOff.*]` sections at every start
  and adds ours.
- Global shortcuts file: section names are percent-encoded
  (`[Control%2BAlt%2BDelete.1001]`), commands use `Exec=`.
- No screen locker (ninja has no password): `lock_screen_before_power_actions=false`
  (session.conf) and `[Screensaver] lock_command=true` (lxqt.conf); otherwise
  LXQt shows "'xdg-screensaver lock' kan niet worden uitgevoerd" at suspend,
  shutdown or the Lock button.
- Panel text plugin: `customcommand` (keys `command`, `runWithBash`,
  `repeat`, `repeatTimer`).

**Nix and boot**
- Only 3 system generations are kept (systemd-boot `configurationLimit`,
  `nix-gc` `preStart` deletes older profiles): the EliteBooks have 128 GB.
- `nix-flatpak` is pinned with `ref=refs/tags/...` (that repo also has a
  branch with the same name).

**Other**
- WSL: `.local` names only resolve through Windows; sequential lookups take
  ~2.5 s per missing name, so `update-laptops.sh` resolves in parallel in
  PowerShell.
- BIOS updates: not possible through fwupd for these models (not on LVFS).
- HP ProBook: Secure Boot must be off for the install stick; HP asks for a
  4-digit code at the next start to confirm.
