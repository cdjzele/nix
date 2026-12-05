# Classroom laptops (NixOS)

One NixOS configuration for 20 HP EliteBook 840 G1 laptops (`lab-01` … `lab-20`),
built to match the working Lubuntu reference laptop:

| What | How |
|---|---|
| Desktop | XFCE (light), auto-login as `ninja`, Dutch (BE), Belgian keyboard |
| Browser | Google Chrome (not the Chromium snap, which failed SPIKE firmware updates), no Google account needed |
| Web apps | LEGO SPIKE, MakeCode micro:bit, Scratch, Delightex — force-installed by Chrome policy, with desktop icons |
| TurboWarp | Flathub `org.turbowarp.TurboWarp` |
| LEGO SPIKE USB | udev rules (serial + DFU firmware update), ModemManager disabled |
| micro:bit USB | udev rule for WebUSB/WebHID |
| Bluetooth | BlueZ + blueman, Broadcom BCM20702 firmware (ASUS BT400 dongle), Chrome flag `enable-experimental-web-platform-features` for Web Bluetooth |
| Updates | every laptop pulls `github:cdjzele/nix` daily, activates on next boot |

## Layout

```
flake.nix                      hosts lab-01..lab-20
hardware/elitebook-840-g1.nix  shared hardware config (disk by label, BIOS boot)
modules/base.nix               locale, network, nix, auto-upgrade, ssh
modules/users.nix              admin + ninja (pupil)
modules/desktop.nix            XFCE, LightDM auto-login, flatpak/TurboWarp
modules/chrome.nix             Chrome + policies + web apps
modules/robotics.nix           udev rules, Bluetooth, firmware
install.sh                     wipe + install one laptop from the live USB
```

## Before the first install

1. **Admin password**: `mkpasswd -m yescrypt` and put the hash in `modules/users.nix`
   (the build refuses to continue while it says `REPLACE-ME`).
   Optionally add your SSH public key there too.
2. **Lock the inputs**: on any machine with Nix, run `nix flake lock` and commit
   `flake.lock`. Laptops then all build exactly the same versions.
3. Commit and push.

## Making the USB stick (once)

1. Download the NixOS 26.11 **minimal** ISO from <https://nixos.org/download>.
2. Write it to a USB stick with Balena Etcher, Ventoy, or
   `sudo dd if=nixos-minimal-*.iso of=/dev/sdX bs=4M status=progress` (erases the stick).

## Installing a laptop

> Install **one** laptop first and test everything before doing the rest.

1. Plug in a network cable if possible (easier than Wi-Fi).
2. Insert the USB stick, switch the laptop on and press **F9** for the boot menu
   (EliteBook; **F10** opens the BIOS setup). Choose the USB stick.
3. NixOS starts on a text console. **Wi-Fi only:** `sudo nmtui` →
   *Activate a connection* → pick the network.
4. Download the install script:
   ```
   curl -LO https://raw.githubusercontent.com/cdjzele/nix/main/install.sh
   ```
5. Run it with this laptop's name (`lab-01` … `lab-20`, each one different):
   ```
   sudo bash install.sh lab-07
   ```
6. It shows the disk and asks for confirmation: type **YES** (capitals).
   **This erases the whole laptop.**
7. Wait for the download and install (roughly 10–30 minutes).
8. When it prints *Done*, run `reboot` and remove the USB stick.
9. Put a sticker with the name (`lab-07`) on the laptop.

## Checking a freshly installed laptop

1. It logs in automatically as `ninja`.
2. Open Chrome once: SPIKE, MakeCode, Scratch and Delightex appear on the desktop.
   TurboWarp appears after the first login (Flathub download in the background).
3. LEGO hub over USB: connect in the SPIKE app (let a firmware update finish if asked).
4. micro:bit over USB: *Connect device* in MakeCode, then *Download*.
5. Bluetooth: plug in the ASUS dongle, then connect the SPIKE hub
   (press its Bluetooth button) via *Connect → Bluetooth* in the SPIKE app.
6. Admin tasks: log out and log in as `admin`, or `ssh admin@lab-07`.

## Maintaining

- Change something → commit → push. Every laptop picks it up within a day and
  switches on the next reboot.
- Update software: `nix flake update`, commit `flake.lock`, push.
- Apply now on one laptop: `sudo nixos-rebuild switch --flake github:cdjzele/nix`
- Something broke? Pick an older generation in the boot menu.

## Notes

- `ninja` has no password and no admin rights; files in its home folder persist.
- TurboWarp's desktop icon is copied on login; XFCE may ask once to trust the launcher.
