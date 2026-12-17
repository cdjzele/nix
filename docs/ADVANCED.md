# Classroom laptops: details

The details behind the [README](../README.md): what is on the laptops, the
install stick, installing without it, the update scripts and keys, and
adding a model. (For developers and AI agents: [AGENTS.md](../AGENTS.md).)

## Models and names

One NixOS configuration for the classroom laptops, built to match the working
Lubuntu reference laptop. The install script detects the model itself:

| Model | Model name in configurations / hardware file |
|---|---|
| HP EliteBook 840 G1 | `hp-elitebook-840-g1` |
| HP ProBook 650 G5 | `hp-probook-650-g5` |
| Dell Latitude 5480 | `dell-latitude-5480` |
| Dell Latitude E5430 (old, hard disk, 4 GB) | `dell-latitude-e5430` |

Each laptop gets a number (1–99) at install time and is then called
`cdj-zele-NN` (e.g. `cdj-zele-08`). Any number works with any model; just
don't use the same number twice. The laptop then follows the configuration
`cdj-zele-NN-<model>`, e.g. `cdj-zele-08-dell-latitude-5480`.

All laptops boot with **UEFI**.

## What is on the laptops

| What | How |
|---|---|
| Desktop | LXQt (Papirus icons, xfwm4 with large title bars; one bottom panel as on Lubuntu, slightly larger, with a button for every app; panel reset at every boot; Windows key opens the menu; CoderDojo wallpaper with Chrome and the terminal in the left column and the app icons in a row under the logo — `scripts/make-wallpaper.py`), auto-login as `ninja`, no screen lock, screen off after 5 minutes idle, Dutch (BE), Belgian keyboard |
| Browser | Google Chrome (not the Chromium snap, which failed SPIKE firmware updates), no Google account needed |
| Web apps | LEGO SPIKE, MakeCode micro:bit, Scratch, Delightex, ViKiD — force-installed by Chrome policy, with desktop icons (renamed to short names at every boot); ViKiD opens on https://vikid.be/play?classroom=2 (`start` in `modules/web-apps.nix`) |
| More web apps | Snap!, MakeCode Arcade, MicroBlocks — Snap! and Arcade in the menu and bottom bar only, MicroBlocks also on the desktop; open in a Chrome app window (`siteApps` in `modules/desktop.nix`). Snap! and MicroBlocks start in Dutch, Snap! at 125% (preset at login, `modules/site-settings.py`) |
| Zed | Text/code editor (nixpkgs `zed-editor`; needs a Vulkan graphics driver); AI features and telemetry off |
| TurboWarp | Flathub `org.turbowarp.TurboWarp`; Scratch that works without internet; menu and bottom bar only |
| LEGO SPIKE USB | udev rules (serial + DFU firmware update), ModemManager disabled |
| micro:bit USB | udev rule for WebUSB/WebHID |
| Bluetooth | BlueZ + blueman; Dell 5480, ProBook: built-in; Dell E5430: built-in on some, else a USB dongle; HP: ASUS BT400 dongle (Broadcom BCM20702 firmware included); Chrome flag `enable-experimental-web-platform-features` for Web Bluetooth |
| Updates | only when the admin decides: `scripts/update-laptops.sh`, or the "Release" button on GitHub (laptops update to the release at their next start) |

## Layout

```
flake.nix                       models (one configuration each)
hardware/hp-elitebook-840-g1.nix
hardware/hp-probook-650-g5.nix
hardware/dell-latitude-5480.nix
hardware/dell-latitude-e5430.nix per-model kernel modules
modules/boot.nix                UEFI boot (systemd-boot), disks by label
modules/base.nix               locale, network, nix, ssh
modules/users.nix              admin + ninja (pupil)
modules/desktop.nix            LXQt, LightDM auto-login, flatpak/TurboWarp
modules/chrome.nix             Chrome + policies + web apps
modules/robotics.nix           udev rules, Bluetooth, firmware
scripts/update-laptops.sh      update the laptops (run by the admin)
modules/updates.nix            cdj-update-all, update to the release at start
.github/workflows/release.yml  "Release" button: set the release to main
install.sh                     wipe + install one laptop from the live USB
                               (detects the model, installs cdj-zele-NN-<model>)
installer/iso.nix              the install USB stick (AZERTY, starts by itself)
installer/start.sh             its start script: network, number, list stick
```

## Before the first install

1. **Admin password**: `mkpasswd -m yescrypt` and put the hash in `modules/users.nix`
   (the build refuses to continue while it says `REPLACE-ME`).
   Optionally add your SSH public key there too.
2. **Lock the inputs**: `flake.lock` must be committed. Without it, the install
   fails with *cannot write modified lock file of flake 'github:cdjzele/nix'*.
   To (re)generate it on a machine with Nix: `nix flake lock`. Without Nix,
   use Docker (from the repository folder; also checks that every model builds):
   ```
   docker run --rm -v "$PWD":/src -w /src nixos/nix sh -c '
     git config --global --add safe.directory /src
     nix --extra-experimental-features "nix-command flakes" flake lock
     for m in hp-elitebook-840-g1 hp-probook-650-g5 dell-latitude-5480 dell-latitude-e5430; do
       nix --extra-experimental-features "nix-command flakes" eval --raw \
         ".#nixosConfigurations.cdj-zele-01-$m.config.system.build.toplevel.drvPath"; echo
     done
     chown -R '"$(id -u):$(id -g)"' /src'
   ```
   The last line gives the files back to you (Docker runs as root).
   New files must be known to git first (`git add`), or Nix does not see them.
3. Commit and push.

## Making the install USB stick (once)

The repository builds its own install stick: the NixOS minimal installer
with a Belgian AZERTY keyboard, which starts the installer by itself and only
asks for the laptop number.

1. Build the image (on a machine with Nix: `nix build .#installer-iso`; or
   with Docker, from the repository folder, ~1 GB download, a few minutes):
   ```
   docker run --rm -v "$PWD":/src -w /src nixos/nix sh -c '
     git config --global --add safe.directory /src
     nix --extra-experimental-features "nix-command flakes" build .#installer-iso -o /tmp/result
     mkdir -p out && cp /tmp/result/iso/*.iso out/
     chown -R '"$(id -u):$(id -g)"' /src'
   ```
   Result: `out/cdj-zele-installer.iso` (not stored in git).
2. Write it to a USB stick with Balena Etcher or Rufus (DD mode), or
   `sudo dd if=out/cdj-zele-installer.iso of=/dev/sdX bs=4M status=progress`.
   This erases the stick. (Ventoy is not recommended: see the laptop list below.)

The stick only contains the installer. The laptop configuration itself is
always downloaded fresh from GitHub (the release, the version the other
laptops run; `CDJ_REF=main` before `install.sh` takes the newest `main`
instead), so the stick does not need to be rebuilt
after a change, only after a NixOS release upgrade.

### Optional: laptop list stick

The install stick itself is read-only, so the laptop numbers are remembered on
a **second USB stick**: format any small stick as FAT32 or exFAT with the
label **`CDJ`** (or put an empty file `cdj-laptops.txt` on it). Keep it
plugged in next to the install stick. The installer then keeps a list there,
one line per laptop: number, serial number, model, date. With it:

- a laptop that was installed before gets its old number again;
- a new laptop gets the next free number;
- reusing a number of another laptop asks for confirmation.

Laptops missing from the list (e.g. installed with an old install stick, or
a number typed in by hand): turn them on, put the list stick in the PC and
run `scripts/update-laptops.sh --list /mnt/d/cdj-laptops.txt`. It adds every
laptop it finds with its serial number. From WSL, first make the stick
visible: `sudo mkdir -p /mnt/d && sudo mount -t drvfs D: /mnt/d` (D: = the
stick's drive letter); afterwards `sudo umount /mnt/d`, then eject it in
Windows.

Without your PC (e.g. in the library), on any laptop: put the list stick
in, open a terminal and run `cdj-update-all --list /run/media/ninja/CDJ/cdj-laptops.txt`
(asks for the admin password; `CDJ` is the stick's name). It asks all
laptops on the network over the update key.

**Wi-Fi (e.g. the library's):** put a text file `cdj-wifi.txt` on the list
stick, one line per network: the network name, `|`, the password (no `|`
and no password for an open network):

```
# network name|password
Bibliotheek Zele|the password from the door
```

The installer then connects to it by itself when there is no cable, and
every installed laptop connects to these networks automatically. Laptops
that are already installed get them with
`scripts/update-laptops.sh --wifi cdj-wifi.txt` (from a copy of the file
on your PC). Never put this file in the repository: GitHub is public.

Without the list stick, the installer just asks for the number. (Ventoy keeps
the ISO on a writable partition, but it most likely locks that partition while
the installer runs, so it cannot hold the list.)

## Installing a laptop

> Install **one** laptop first and test everything before doing the rest.

1. Plug in a network cable if possible (easier than Wi-Fi).
2. Insert the install stick (and the list stick), switch the laptop on and
   open the boot menu:
   - HP EliteBook / ProBook: **F9** (BIOS setup: F10)
   - Dell Latitude: **F12** (BIOS setup: F2)

   Choose the **UEFI** entry for the USB stick. (On the EliteBook, set
   *Boot Mode* to *UEFI Native* or *UEFI Hybrid* in the BIOS; Secure Boot off.
   On the ProBook and the Dell, Secure Boot off.) The install script refuses to run when the
   stick was started in legacy mode.

   **HP ProBook 650 G5** (starts the Windows installer instead of the stick?
   Then Secure Boot is still on: the stick is not signed for it, so the laptop
   silently skips it):
   - Switch on and tap **Esc** repeatedly: *Startup Menu* (F9 boot menu,
     F10 setup). If Windows starts anyway, it was only hibernated: hold the
     power button 5 s, then try again.
   - F10 → *Advanced → Secure Boot Configuration*: **Secure Boot disabled**,
     Legacy Support disabled. *Advanced → Boot Options*: USB Storage Boot
     enabled. Save with F10.
   - At the next start, **type the 4-digit code** shown on screen to confirm
     (otherwise the change is cancelled). Then Esc → F9 → the UEFI USB entry.
   - Still not working: a BIOS administrator password, or HP *Sure Recover*
     (F10 → *Security*), may be in the way.

   In the USB stick's own boot menu, pick the default **Linux LTS** entry
   (LTS = long-term support kernel). Only if some hardware does not work
   (e.g. no Wi-Fi), try the *latest kernel* entry; then that model also needs
   `boot.kernelPackages = pkgs.linuxPackages_latest;` in its `hardware/` file.
3. The installer starts by itself. Without a cable it opens the Wi-Fi menu:
   pick the network, then *Quit*.
4. It shows the laptop model and serial number and asks for the **laptop
   number** (1–99; with the list stick, just press Enter for the proposed one).
   Number 8 becomes `cdj-zele-08`. The number is saved on the list stick,
   the installer copies what it needs from it (update key, Wi-Fi) and then
   says *"The CDJ stick can be removed now"*: use it for the next laptop
   while this one installs.
5. It shows the disk and asks for confirmation: type **YES** (capitals).
   **This erases the whole laptop.**
6. Wait for the download and install (roughly 10–30 minutes).
7. When it says *Done*, remove the install stick and press Enter to restart.
8. Put a sticker with the name (`cdj-zele-08`) on the laptop.

If something goes wrong, the installer stops and shows the error; `sudo
cdj-install` starts it again. Alt+F2 gives a second console for looking around.

### Without the custom stick

The plain NixOS 26.11 **minimal** ISO from <https://nixos.org/download> works
too, with a few more steps after booting it:

1. Switch the keyboard to AZERTY: type `sudo loqdkeys be)lqtin&` (see
   [below](#switching-the-live-usb-to-azerty)).
2. **Wi-Fi only:** `sudo nmtui` → *Activate a connection* → pick the network.
3. Run the install script with the laptop number, e.g. 8 (tiny URL):
   ```
   curl -fsSL https://is.gd/OLyJUg | sudo bash -s 8
   ```
   With more than one internal disk, add it at the end:
   `curl -fsSL https://is.gd/OLyJUg | sudo bash -s 8 /dev/nvme0n1`.
   Long version: `curl -fsSLO https://raw.githubusercontent.com/cdjzele/nix/main/install.sh`
   and `sudo bash install.sh 8`.
4. Continue at step 5 above; after *Done*, run `reboot`.

### Switching the live USB to AZERTY

The NixOS live USB uses a US QWERTY layout, so on these Belgian AZERTY laptops
most keys are in the wrong place until you switch. The command is:

```
sudo loadkeys be-latin1
```

but because the layout is still QWERTY while you type it, press these keys
on the AZERTY keyboard:

| To get | Press (AZERTY key) |
|---|---|
| `a` | **Q** |
| `-` | **)** (right of the 0 key, no Shift) |
| `1` | **&** (no Shift) |

So you type `sudo loqdkeys be)lqtin&` and press Enter. From then on the
keyboard behaves as printed. (Only the live USB needs this; the installed
laptops are Belgian AZERTY already.)

## Checking a freshly installed laptop

1. It logs in automatically as `ninja`.
2. All app icons are on the desktop and in the bottom bar from the first start
   (Snap!, MakeCode Arcade and TurboWarp only in the bar and menu).
   The web apps work right away: until Chrome has installed them (it does so
   in the background while it is open, about a minute), they open as a
   website window. TurboWarp works once Flathub has downloaded it (a few
   minutes).
3. LEGO hub over USB: connect in the SPIKE app (let a firmware update finish if asked).
4. micro:bit over USB: *Connect device* in MakeCode, then *Download*.
5. Bluetooth (HP: plug in the ASUS dongle first): connect the SPIKE hub
   (press its Bluetooth button) via *Connect → Bluetooth* in the SPIKE app.
6. Admin tasks: log out and log in as `admin`, or `ssh admin@cdj-zele-08.local`.

## Maintaining

Pushing to GitHub changes nothing on the laptops. They update in two ways,
both only when you decide:

### The release: from your phone, works on any network

The `release` branch on GitHub is the version the laptops should run. At
every start (30 seconds after), each laptop checks it and, if it runs
another version, updates itself to it right away, with a message on the
screen (it keeps working meanwhile; it only needs internet, nothing has to
reach the laptop). What is only set at start (e.g. the desktop layout)
follows at the next start.

To update all laptops, e.g. before a session:

1. Set the release to the newest version: on GitHub (website or app):
   **Actions → Release → Run workflow**. (`scripts/update-laptops.sh` also
   does this when it updates all laptops.) Each release gets the next
   number (tag `r1`, `r2`, ... on GitHub).
2. Start the laptops about 10 minutes before the session. "Laptop
   bijgewerkt" appears when one is done. The bottom bar (next to the clock)
   shows the laptop's name and release, e.g. "cdj-zele-08 r3", or
   "bijwerken…" while it updates; `--status` or `cdj-update-all --status`
   shows them too.

A laptop that cannot reach GitHub (no internet) just starts as it was and
tries again at its next start.

**Going back** to an older release (e.g. r2): press Release and fill in
`r2` under *version* (or `scripts/update-laptops.sh r2 --reboot`). The
release then points to r2 again and every laptop returns to it at its next
start. On one laptop only, for a test: `sudo cdj-self-update switch r2`
(lasts until its next start, when it follows the release again); `sudo
cdj-self-update status` shows the release and commit it runs. The boot menu
also has the last 3 versions.

### The update script: from a PC on the same network

Run it from a PC with the admin SSH key (Linux, or WSL on Windows), on the
same network as the laptops (a guest Wi-Fi may block this: then use a switch
with cables, see below, or the release):

```
scripts/update-laptops.sh --status     # which version each laptop runs
scripts/update-laptops.sh              # prepare the newest version on all laptops
scripts/update-laptops.sh 3 5 8-11     # ... or only on some laptops
scripts/update-laptops.sh --switch     # apply right away (nobody working on them!)
scripts/update-laptops.sh --reboot     # prepare, then restart them
scripts/update-laptops.sh --wifi FILE  # add the Wi-Fi networks of FILE (see the list stick)
scripts/update-laptops.sh --list FILE  # add the laptops found to cdj-laptops.txt (see the list stick)
scripts/update-laptops.sh r2 --reboot  # release r2 instead of the newest version (going back)
```

- Without `--switch`/`--reboot` it is safe during a lesson: the laptops
  download and build the update (a few minutes of network and CPU), keep
  running the old version, and switch at their **next start**.
- All laptops get exactly the same commit: the newest one on `main`. Without
  laptop numbers, it also sets the release to that commit, so laptops that
  were off update themselves at their next start.
- On a plain switch (no router), the laptops give themselves an address on
  the cable (169.254.x.x, after 45 seconds) and can be reached over it,
  while the internet goes through the Wi-Fi (`cdj-wired`, `cdj-wired-ll` in
  `modules/base.nix`).
- Laptops that are off are skipped; run the script again later for those.
  `--status` shows which ones are behind.
- It uses `sudo` on the laptops without a password through the forwarded SSH
  agent (`ssh -A`), so only a PC with the admin key can do this.
- TurboWarp (Flatpak) is updated with `--switch` or `--reboot`.
- Update software (Chrome, NixOS): normally through the weekly pull request
  of the *Update nixpkgs* workflow (`.github/workflows/update-nixpkgs.yml`):
  it moves `flake.lock` to the newest nixpkgs of the `nixos-26.11` branch
  (security fixes), builds one model and evaluates the others, and opens a
  pull request with the old and new Chrome and Linux versions. Merge it,
  then Release. It needs the repository setting *Settings → Actions →
  General → Allow GitHub Actions to create and approve pull requests*.
  By hand: `nix flake update`, commit `flake.lock`, push. Without Nix: the
  Docker command above, with `flake update` instead of `flake lock`.
- NixOS 26.11 gets security fixes until about the end of June 2027. Before
  that, move to the next version (27.05): change the `nixos-26.11` branch in
  `flake.nix`, update, and test on one laptop first (some options may have
  been renamed).
- **Download cache:** laptop **cdj-zele-07** keeps a copy of every update
  download (`modules/cache.nix`), so with a new nixpkgs each file comes over
  the internet once instead of once per laptop. Switch it on first (on a
  cable if possible); the others can then all update at the same time (a
  file that several laptops want is fetched once, the others wait for it). When it is off, the laptops download
  from the internet as before (after a 5 second try). Another laptop as
  cache: change `cacheHost` in `modules/cache.nix`.
- What did the updates do? On the laptop (any user, also the pupil): `cdj-self-update log`
  (the start-up update since this start, and the end of the last
  `nixos-rebuild` output in `/var/log/cdj-update.log`); `cdj-self-update
  status` shows the version.
- By hand on one laptop (as admin):
  `sudo nixos-rebuild boot --flake github:cdjzele/nix#$(cat /etc/cdj-config)`
- Something broke? Pick an older generation in the boot menu (shown at start;
  the last 3 are kept, see `modules/base.nix`).

### From any laptop: `cdj-update-all`

The same, without a PC: open a terminal on any laptop (Ctrl+Alt+T) and type

```
cdj-update-all --status     # which version each laptop runs
cdj-update-all              # prepare the newest version on all laptops
cdj-update-all --reboot     # update, then restart all laptops (this one last)
cdj-update-all --switch     # apply right away (nobody working on them!)
cdj-update-all 3 5 8-11     # only some laptops
cdj-update-all r2 --reboot  # release r2 (until their next start: the release wins)
```

It asks for the **admin password** (also from the pupil account). Finding the
laptops takes about 20 seconds; laptops that are off are skipped.

It reaches the other laptops with the **update key**: an SSH key whose public
half is in `modules/updates.nix` and that can do nothing but run
`cdj-self-update` (show the version, prepare/apply a GitHub commit, restart).
Its private half must never be in this repository (it is public). It lives:

- on each laptop in `/var/lib/cdj/fleet_key` (readable by root only);
- on the **CDJ list stick** as `cdj-fleet-key`: the installer copies it onto
  every laptop it installs. A laptop installed without it can still be
  updated by the others, but cannot start `cdj-update-all` itself (copy the
  key there by hand: `sudo install -D -m 600 cdj-fleet-key /var/lib/cdj/fleet_key`).

New key (e.g. if the stick is lost): `ssh-keygen -t ed25519 -N "" -C cdj-fleet
-f cdj-fleet-key`, put the `.pub` line in `modules/updates.nix`, update all
laptops, then copy the new private key to the stick and the laptops.

## Notes

- `ninja` has no password and no admin rights; files in its home folder persist.
- Power button (short press): asks "shut down? Ja/Nee" (`lxqt-leave
  --shutdown`) instead of shutting down at once; Ctrl+Alt+Del shows the
  Leave window (shut down, restart, ...). See `powerKeyAction` in
  `modules/desktop.nix`. Holding it 4+ seconds forces the laptop off (BIOS).
- The bottom bar shows the laptop name and release, e.g. `cdj-zele-08 r3`,
  `cdj-zele-08 r2 → r3` while updating, `↻` when a restart is needed
  (`versionText` in `modules/desktop.nix`).
- The web apps open fullscreen, as if F11 was pressed; F11 gives the normal
  window back. Other programs open normally (`cdj-fullscreen` in
  `modules/desktop.nix`).
- Each laptop follows the configuration `cdj-zele-NN-<model>` (e.g.
  `cdj-zele-08-dell-latitude-5480`); the flake has one for every number 01–99
  and every model. To renumber a laptop, e.g. to 12:
  `sudo nixos-rebuild boot --flake github:cdjzele/nix#cdj-zele-12-dell-latitude-5480`
  and reboot.
- New laptop of a known model: just install it with a new number.
- New model: add a file in `hardware/`, a line in `models` in `flake.nix`,
  and a line in the model detection in `install.sh` (match on
  `cat /sys/class/dmi/id/product_name`). Until then the script refuses to
  install on it.
