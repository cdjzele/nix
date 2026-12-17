# CoderDojo Zele classroom laptops

The classroom laptops run [NixOS](https://nixos.org). Every laptop is set up
exactly the same way from this repository, and one button updates them all.

## Before a session

1. **Changed something?** Press the Release button: on GitHub (website or
   app) go to
   [Actions → Release](https://github.com/cdjzele/nix/actions/workflows/release.yml)
   → **Run workflow**. Nothing changed? Skip this.
2. **Start the laptops** about 10 minutes before the session. They connect to
   the Wi-Fi and update themselves when needed ("Laptop wordt bijgewerkt").
3. Bottom right, next to the clock, each laptop shows its name and release,
   e.g. **`cdj-zele-08 r3`**. While it updates: `cdj-zele-08 r2 → r3`; `↻`
   means "restart to finish". All the same number? Then all laptops are up
   to date.

A laptop without internet just starts as it was and tries again next time.

## Security updates

The laptops never update by themselves, not even Chrome. Every Wednesday,
GitHub checks for security updates (Chrome, Linux and everything else). When
there are any, you get a **pull request** "Security updates: newer nixpkgs"
(GitHub notifies you; it lists the new Chrome and Linux versions).

1. Open it (GitHub → **Pull requests**) and press **Merge pull request**.
2. Press **Release** (see above). The laptops update at their next start.

**These updates are big:** the pull request says how much each laptop must
download (often 2-3 GB; on the library hotspot 1-2 hours per laptop). Never
press Release just before a dojo: release, then start the laptops when there
is time, with **cdj-zele-07** on (it keeps a copy for the others, so each
file comes over the internet only once; all laptops can update together).

No pull request? Then there was nothing new. Want to check now: Actions →
[Update nixpkgs](https://github.com/cdjzele/nix/actions/workflows/update-nixpkgs.yml)
→ **Run workflow**. Merge one at least once a month: Chrome gets security
fixes every few weeks.

## On the laptops

- Pupils are logged in automatically (account `ninja`, no password), in
  Dutch, with a Belgian keyboard.
- The apps are on the desktop and in the bottom bar: ViKiD, SPIKE, MakeCode,
  MicroBlocks, Scratch, Delightex; Snap!, MakeCode Arcade and TurboWarp
  (Scratch without internet) are in the bottom bar and the menu.
- Web apps open fullscreen. **F11** gives the normal window back.
- **Power button** (short press): asks "shut down?" (Ja/Nee).
  **Ctrl+Alt+Del**: a window to shut down or restart. Holding the power
  button 4 seconds forces the laptop off.
- Desktop and settings are reset at every start; saved files stay.
- Admin work: log out and log in as `admin`.

## Installing a laptop

You need the **install stick** and, ideally, the **CDJ list stick** (it
remembers the laptop numbers and the Wi-Fi password). Installing erases the
laptop completely.

1. Plug in a network cable if you can, and both sticks.
2. Switch on and open the boot menu: **F9** on HP, **F12** on Dell. Choose the
   **UEFI** USB entry. (Secure Boot must be off in the BIOS: F10 on HP, F2
   on Dell. ProBook starts Windows instead? See
   [the details](docs/ADVANCED.md#installing-a-laptop).)
3. The installer starts by itself. Press Enter for the proposed number (or
   type one). When it says *"The CDJ stick can be removed now"*, move the CDJ
   stick to the next laptop. Type **YES** to confirm.
4. Wait 10–30 minutes. At *Done*, remove the sticks and press Enter.
5. Put a sticker with the name (e.g. `cdj-zele-08`) on the laptop.

## Something wrong?

| Problem | Try this |
|---|---|
| A new laptop has no Wi-Fi | Put `cdj-wifi.txt` on the CDJ stick before installing, or see [Wi-Fi](docs/ADVANCED.md#optional-laptop-list-stick). |
| Wi-Fi is off on a laptop | Network icon bottom right → enable Wi-Fi (or the Wi-Fi key, e.g. F12 on the EliteBook). |
| A laptop doesn't update, or the bar stays on `→` | Check the internet, restart it, and look at the bottom bar. To see why: Ctrl+Alt+T, type `cdj-self-update log` (works as the pupil too). |
| A release broke something | Go back: press Release with an older version filled in (e.g. `r2`); the laptops return to it at their next start. Then fix it and release again. |

## More

- [docs/ADVANCED.md](docs/ADVANCED.md): everything in detail (install stick,
  update scripts, keys, network, adding a laptop model).
- [AGENTS.md](AGENTS.md): for developers and AI agents working on this
  repository.
