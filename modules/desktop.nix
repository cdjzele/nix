# LXQt desktop (as on Lubuntu), auto-login as "ninja", TurboWarp via Flathub.
{ config, lib, pkgs, ... }:
let
  # Mark a config file as the user's own (LXQt writes this marker itself).
  userFile = builtins.replaceStrings [ "[General]\n" ] [ "[General]\n__userfile__=true\n" ];

  # Buttons in the bottom bar and desktop icons: launchers from the system
  # (launcherFiles below), so they are there from the first start.
  apps = "/run/current-system/sw/share/applications";
  # The web apps force-installed by Chrome (chrome.nix), with the names shown
  # under their icons (Chrome takes the website's name, e.g.
  # "scratch.mit.edu/projects/editor/").
  webApps = import ./web-apps.nix;

  # Opens a web app. Chrome installs the web apps itself, one by one, but
  # only while it runs (the first time after installing a laptop); asked to
  # open an app that is not installed yet, it shows nothing. Then this opens
  # the website in an app window instead, and Chrome finishes the
  # installations in the background meanwhile.
  # A third argument: the page to open on (see "start" in web-apps.nix);
  # --app-launch-url-for-shortcuts-menu-item opens an installed app on
  # another page of its site (tested with ViKiD's /play).
  webAppLauncher = pkgs.writeShellScript "cdj-webapp" ''
    id=$1 url=$2 start=''${3:-}
    if [ -d "$HOME/.config/google-chrome/Default/Web Applications/Manifest Resources/$id" ]; then
      exec google-chrome-stable --profile-directory=Default --app-id="$id" \
        ''${start:+--app-launch-url-for-shortcuts-menu-item="$start"}
    fi
    exec google-chrome-stable --profile-directory=Default --app="''${start:-$url}"
  '';
  webAppFile = a: "chrome-${a.id}-Default.desktop";

  # More websites, only in the menu and the bottom bar (not on the desktop).
  # Not installed by Chrome but opened in an app window (--app), with our
  # own launcher: Chrome's app ids for these cannot be predicted here.
  # Chrome names such windows after the address (WM_CLASS, used by the bar
  # to group them): host + path with "/" as "_".
  siteApps = [
    { key = "snap"; name = "Snap!"; url = "https://snap.berkeley.edu/snap/snap.html";
      comment = "Blocks programming, like Scratch but further";
      settings = { "-snap-setting-language" = "nl"; "-snap-setting-magnification" = "1.25"; }; }
    { key = "makecode-arcade"; name = "MakeCode Arcade"; url = "https://arcade.makecode.com/";
      comment = "Make retro games with blocks, JavaScript or Python"; }
    { key = "microblocks"; name = "MicroBlocks"; url = "https://microblocks.fun/run/microblocks.html";
      comment = "Live blocks programming for the micro:bit";
      settings = { user-prefs = builtins.toJSON { locale = "nl"; }; }; }
  ];
  siteAppFile = a: "cdj-${a.key}.desktop";
  microBlocks = lib.findFirst (a: a.key == "microblocks") null siteApps;
  # Their settings (Dutch, Snap! at 125%), preset in Chrome at login: these
  # sites keep them in the browser (localStorage). See site-settings.py.
  siteSettings = pkgs.writeText "cdj-site-settings.json" (builtins.toJSON
    (lib.listToAttrs (map (a: {
      name = lib.concatStringsSep "/" (lib.take 3 (lib.splitString "/" a.url));   # origin
      value = a.settings;
    }) (lib.filter (a: a ? settings) siteApps))));
  sitePython = pkgs.python3.withPackages (p: [ p.plyvel ]);
  wmClass = url: let rest = lib.removePrefix "https://" url; in
    builtins.replaceStrings [ "/" ] [ "_" ]
      (lib.head (lib.splitString "/" rest) + "_/" + lib.concatStringsSep "/" (lib.tail (lib.splitString "/" rest)));

  # Launchers for the web apps and TurboWarp, part of the system so they are
  # there (with proper names and icons) from the very first start: Chrome
  # only makes its own launchers when it installs the web apps at the first
  # login, and Flathub installs TurboWarp a few minutes after the first
  # start. Same file names as Chrome's and Flatpak's own launchers, so the
  # menu shows each app once. Icons: assets/icons, copied from a laptop.
  # The Exec line of a web app's launcher. The start page is quoted: "?" (as
  # in ?classroom=2) is a reserved character in desktop files.
  webAppExec = a: "Exec=${webAppLauncher} ${a.id} ${a.url}"
    + lib.optionalString (a ? start) " \"${a.start}\"";
  # TurboWarp comes from Flathub a few minutes after a laptop's first start
  # (about 5 minutes on a Dell E5430 with a hard disk). Before that, a click
  # on its icon did nothing at all; now it says so (in Dutch).
  turboWarpLauncher = pkgs.writeShellScript "cdj-turbowarp" ''
    if flatpak info org.turbowarp.TurboWarp >/dev/null 2>&1; then
      exec flatpak run org.turbowarp.TurboWarp "$@"
    fi
    exec ${pkgs.libnotify}/bin/notify-send -a TurboWarp -i dialog-information -t 10000 \
      "TurboWarp wordt nog geïnstalleerd" \
      "Dat gebeurt vanzelf na de eerste start van de laptop. Probeer het over enkele minuten opnieuw."
  '';
  launcherFiles = pkgs.symlinkJoin {
    name = "cdj-launchers";
    paths = map (a: pkgs.writeTextDir "share/applications/${webAppFile a}" ''
      [Desktop Entry]
      Version=1.0
      Type=Application
      Terminal=false
      Name=${a.name}
      ${webAppExec a}
      Icon=${../assets/icons + "/${a.id}.png"}
      StartupWMClass=crx_${a.id}
    '') webApps ++ map (a: pkgs.writeTextDir "share/applications/${siteAppFile a}" ''
      [Desktop Entry]
      Version=1.0
      Type=Application
      Terminal=false
      Name=${a.name}
      Comment=${a.comment}
      Exec=google-chrome-stable --app=${a.url}
      Icon=${../assets/icons + "/${a.key}.png"}
      StartupWMClass=${wmClass a.url}
      Categories=Education;
    '') siteApps ++ [
      (pkgs.writeTextDir "share/applications/org.turbowarp.TurboWarp.desktop" ''
        [Desktop Entry]
        Type=Application
        Terminal=false
        Name=TurboWarp
        Comment=Scratch with a compiler, dark mode and addons
        Exec=${turboWarpLauncher} %U
        Icon=${../assets/icons/turbowarp.png}
        StartupWMClass=turbowarp-desktop
        MimeType=application/x.scratch.sb3;application/x.scratch.sb2;application/x.scratch.sb;
        Categories=Development;
      '')
    ];
  };
  launchers = map (f: "${apps}/${f}") ([
    "google-chrome.desktop"
    "pcmanfm-qt.desktop"
  ] ++ map webAppFile webApps ++ [
    (siteAppFile microBlocks)
  ] ++ map siteAppFile (lib.filter (a: a != microBlocks) siteApps) ++ [
    # TurboWarp: Scratch without internet (Snap! is the better "advanced
    # Scratch", but needs internet), so not on the desktop any more.
    "org.turbowarp.TurboWarp.desktop"
    "dev.zed.Zed.desktop"
  ]);
  # Desktop icons: under the computer/network/home/trash column, and in one
  # row under the logo, left to right. Copied to the desktop folder at boot,
  # as <desktop file name> = <launcher in ${apps}>. The web apps get their
  # own file names there: Chrome rewrites files named like its own
  # launchers when it starts (long name again, icon moved).
  desktopColumn = [
    { file = "google-chrome.desktop"; from = "google-chrome.desktop"; }
    { file = "qterminal.desktop"; from = "qterminal.desktop"; }
  ];
  webAppIcon = i: let a = lib.elemAt webApps i; in
    { file = "cdj-${lib.toLower a.name}.desktop"; from = webAppFile a; };
  desktopRow = [
    (webAppIcon 4)  # ViKiD
    (webAppIcon 0)  # SPIKE
    (webAppIcon 1)  # MakeCode
    { file = siteAppFile microBlocks; from = siteAppFile microBlocks; }
    (webAppIcon 2)  # Scratch
    (webAppIcon 3)  # Delightex
  ];
  fileNames = l: lib.concatMapStringsSep " " (i: lib.escapeShellArg i.file) l;

  # Chrome (re)writes its own menu launchers (~/.local/share/applications)
  # with the website's title as name, e.g.
  # "scratch.mit.edu/projects/editor/". This puts our names back; it runs
  # whenever that folder changes (systemd path unit below).
  # Also its start command: ours, so the app opens on its start page
  # ("start" in web-apps.nix) and works before Chrome has installed it.
  webAppNames = pkgs.writeShellScript "cdj-webapp-names" (lib.concatMapStrings (a:
    let exec = webAppExec a; in ''
    f=/home/ninja/.local/share/applications/${webAppFile a}
    if [ -f "$f" ] && ! grep -qx 'Name=${a.name}' "$f"; then
      sed -i 's/^Name=.*/Name=${a.name}/' "$f"
    fi
    if [ -f "$f" ] && ! grep -qxF '${exec}' "$f"; then
      sed -i '0,/^Exec=/s|^Exec=.*|${exec}|' "$f"
    fi
  '') webApps);

  # Shown in the bottom bar (next to the clock), short: the laptop name and
  # its release number (no commit id: "sudo cdj-self-update status" shows
  # that), e.g. "cdj-zele-08 r3"; "cdj-zele-08 r2 → r3" while the update at
  # start (cdj-boot-update) runs; "cdj-zele-08 r3 ↻" when a new version
  # waits for a restart; "cdj-zele-08 test" when it runs a version that is
  # not a release. Release numbers: see cdj-self-update.
  # Brightness keys (only on models where nothing else handles them, see
  # hardware/hp-probook-650-g5.nix): 10% steps, never below 10% (a black
  # screen looks like a broken laptop). LXQt's own brightness tool needs the
  # setuid pkexec, which this NixOS version no longer installs; the pupil
  # may write the brightness directly instead (udev rule + group video).
  brightness = pkgs.writeShellApplication {
    name = "cdj-brightness";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      dir=""
      for d in /sys/class/backlight/intel_backlight /sys/class/backlight/*; do
        if [ -w "$d/brightness" ]; then dir=$d; break; fi
      done
      [ -n "$dir" ] || { echo "no writable backlight"; exit 1; }
      max=$(cat "$dir/max_brightness"); cur=$(cat "$dir/brightness")
      step=$((max / 10))
      case "''${1:-}" in
        up) new=$((cur + step)) ;;
        down) new=$((cur - step)) ;;
        *) echo "usage: cdj-brightness up|down"; exit 2 ;;
      esac
      [ "$new" -le "$max" ] || new=$max
      [ "$new" -ge "$step" ] || new=$step
      echo "$new" >"$dir/brightness"
    '';
  };
  # Installed as a command (systemPackages) and run by the bar through
  # /run/current-system: so after a live update the bar runs the NEW
  # version of this script at once. With the script's own store path in
  # panel.conf (written at boot), the bar kept the old script until a
  # restart (r11 -> r12 showed "r12" without the new "↻").
  versionText = pkgs.writeShellScriptBin "cdj-version-text" ''
    sw=/run/current-system/sw/bin
    num() {
      ${pkgs.gawk}/bin/awk -v r="$1" '$1 == r { n = $2 } END { if (n != "") print "r" n }' \
        /var/lib/cdj-release/known 2>/dev/null
    }
    text="$(cat /proc/sys/kernel/hostname)"
    n=$(num "$($sw/nixos-version --configuration-revision 2>/dev/null)")
    # Not a release (e.g. a version put on by hand for testing): "test".
    if [ -n "$n" ]; then text="$text $n"; else text="$text test"; fi
    # "→ rN" only while it really moves to another version: the update
    # service also runs while it waits for the internet (no target yet), and
    # after the new version is on while TurboWarp (Flatpak) updates; that
    # showed "→" alone, or "r8 → r8".
    t=$(cat /run/cdj-release-target 2>/dev/null)
    if [ -n "$t" ] && [ "$t" != "$n" ] && \
        [ "$($sw/systemctl is-active cdj-boot-update.service)" = activating ]; then
      text="$text → $t"
      # Sign of life (updates can take long on the older laptops): turns one
      # step at each refresh of the bar (10 s), but only while the update
      # log was written in the last 2 minutes, so it stands still when the
      # update is stuck.
      now=$(${pkgs.coreutils}/bin/date +%s)
      logt=$(${pkgs.coreutils}/bin/stat -c %Y /var/log/cdj-update.log 2>/dev/null || echo 0)
      if [ $((now - logt)) -lt 120 ]; then
        frames=(◐ ◓ ◑ ◒)
        text="$text ''${frames[$(( now / 10 % 4 ))]}"
      fi
    # "↻": restart needed. Either the next start has a newer version, or the
    # new version was put on live (cdj-boot-update): then the old kernel and
    # the programs that were already open still run until a restart (the
    # bar showed the new number as if the update was complete).
    else
      cur=$(readlink -f /run/current-system)
      if [ "$cur" != "$(readlink -f /nix/var/nix/profiles/system)" ] || \
          [ "$cur" != "$(readlink -f /run/booted-system)" ]; then
        text="$text ↻"
      fi
    fi
    echo "$text"
  '';
  # The web apps open fullscreen, as if F11 was pressed (so F11 gives the
  # normal window back). Other programs open as they want (fullscreen made
  # them harder to use). devilspie2 sees each new window; for web app
  # windows it maximizes them at once and runs cdj-fullscreen, which
  # presses F11 as soon as the window has the keyboard. (Making the window
  # fullscreen through the window manager instead confuses Chrome's F11.)
  fullscreen = pkgs.writeShellApplication {
    name = "cdj-fullscreen";
    runtimeInputs = [ pkgs.xdotool pkgs.xprop pkgs.gnugrep pkgs.coreutils ];
    text = ''
      id=$1
      active() { xdotool getactivewindow 2>/dev/null || true; }
      full() { xprop -id "$id" _NET_WM_STATE 2>/dev/null | grep -q FULLSCREEN; }
      # Wait (max. 5 s) until the window has the keyboard.
      for _ in $(seq 50); do
        [ "$(active)" = "$id" ] && break
        xdotool windowactivate "$id" 2>/dev/null || true
        sleep 0.1
      done
      sleep 0.2   # let the program finish starting (Chrome may already be fullscreen)
      for _ in 1 2; do
        full && exit 0
        [ "$(active)" = "$id" ] || exit 0
        xdotool key F11
        # A program that was still busy starting may react late: only
        # press again if nothing happened after 1.5 s.
        for _ in $(seq 15); do sleep 0.1; full && exit 0; done
      done
    '';
  };
  devilspieRules = pkgs.writeTextDir "fullscreen.lua" ''
    -- Web app windows: every Chrome window except the normal browser
    -- windows (WM_CLASS "google-chrome", "Google-chrome"). Chrome names an
    -- app window after the app: crx_<id> (installed web apps) or the
    -- website, e.g. vikid.be or snap.berkeley.edu__snap_snap.html (--app
    -- windows: the siteApps, and web apps Chrome has not installed yet).
    if get_window_type() == "WINDOW_TYPE_NORMAL"
        and get_window_class() == "Google-chrome"
        and get_class_instance_name() ~= "google-chrome" then
      maximize()
      os.execute("${fullscreen}/bin/cdj-fullscreen " .. get_window_xid() .. " &")
    end
  '';
  # At the pupil's login: mark the desktop launchers as trusted (else the
  # file manager asks before starting them), then watch for new windows.
  sessionStart = pkgs.writeShellScript "cdj-session-start" ''
    [ "$USER" = ninja ] || exit 0
    # Website settings in Chrome (only while Chrome is not running).
    if ! ${pkgs.procps}/bin/pgrep -u ninja -x chrome >/dev/null; then
      ${sitePython}/bin/python3 ${./site-settings.py} ${siteSettings} \
        "$HOME/.config/google-chrome/Default" || true
    fi
    desk=$(${pkgs.xdg-user-dirs}/bin/xdg-user-dir DESKTOP)
    for f in "$desk"/*.desktop; do
      ${pkgs.glib.bin}/bin/gio set "$f" metadata::trust true || true
    done
    exec ${pkgs.devilspie2}/bin/devilspie2 --folder ${devilspieRules}
  '';
  quicklaunch = lib.concatStrings (lib.imap1
    (i: f: "apps\\${toString i}\\desktop=${f}\n") launchers)
    + "apps\\size=${toString (lib.length launchers)}";
in
{
  services.xserver.enable = true;
  services.xserver.desktopManager.lxqt.enable = true;
  services.xserver.displayManager.lightdm.enable = true;
  # Touchpad: "natural" scrolling (the page moves with the fingers, as on a
  # phone or tablet, which the children know). Mouse wheels stay as they are.
  services.libinput.touchpad.naturalScrolling = true;
  services.displayManager.defaultSession = "lxqt";

  services.displayManager.autoLogin = {
    enable = true;
    user = "ninja";
  };

  # Keep it minimal. No screensaver: it locks the screen, and "ninja" has no
  # password to unlock it with. The screen still switches off when idle.
  environment.lxqt.excludePackages = [
    pkgs.xscreensaver
    pkgs.lxqt.qps          # process viewer
    pkgs.lxqt.screengrab   # screenshot tool
  ];

  # Lubuntu-like look: Papirus icons. Network icon in the panel (the
  # Bluetooth one comes from blueman, see robotics.nix).
  environment.systemPackages = with pkgs; [
    brightness
    versionText
    xdg-user-dirs
    papirus-icon-theme
    xfwm4
    zed-editor   # text/code editor (needs a Vulkan GPU driver)
    launcherFiles
  ];
  environment.etc."xdg/autostart/cdj-session.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=CoderDojo session
    Exec=${sessionStart}
  '';

  # Window manager: xfwm4 (from XFCE) instead of Openbox, because it has
  # themes with larger title bars and buttons. Its settings live in xfconf.
  programs.xfconf.enable = true;
  environment.etc."xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml".text = ''
    <?xml version="1.0" encoding="UTF-8"?>
    <channel name="xfwm4" version="1.0">
      <property name="general" type="empty">
        <property name="theme" type="string" value="Default-hdpi"/>
        <property name="title_font" type="string" value="Sans Bold 12"/>
        <property name="workspace_count" type="int" value="4"/>
      </property>
    </channel>
  '';

  environment.etc."cdj/xfwm4-small.xml".text = builtins.replaceStrings
    [ "Default-hdpi" "Sans Bold 12" ] [ "Default" "Sans Bold 10" ]
    config.environment.etc."xdg/xfce4/xfconf/xfce-perchannel-xml/xfwm4.xml".text;

  # System-wide LXQt defaults in /etc/xdg (used where the LXQt packages ship
  # no default of their own in etc/xdg).
  # Based on lxqt-session's session.conf, plus the window manager, and no
  # screen lock before suspend (lid closed) or shut down: there is no screen
  # locker (ninja has no password), so LXQt's "xdg-screensaver lock" failed
  # with a message box ("'xdg-screensaver lock' kan niet worden uitgevoerd").
  environment.etc."xdg/lxqt/session.conf".text = ''
    [General]
    leave_confirmation=true
    window_manager=xfwm4
    lock_screen_before_power_actions=false

    [Environment]
    GTK_CSD=0
    GTK_OVERLAY_SCROLLING=0

    [Mouse]
    cursor_size=24
    cursor_theme=whiteglass
    acc_factor=20
    acc_threshold=10
    left_handed=false

    [Keyboard]
    delay=500
    interval=30
    beep=false

    [Font]
    antialias=true
    hinting=true
    dpi=96
  '';
  programs.nm-applet.enable = true;

  # Based on lxqt-session's lxqt.conf: only the icon theme is changed, and
  # "lock the screen" (e.g. the Lock button in the leave window) does
  # nothing instead of failing with a message (no screen locker, see above).
  environment.etc."xdg/lxqt/lxqt.conf".text = ''
    [General]
    theme=Clearlooks
    icon_theme=Papirus
    single_click_activate=false
    tool_button_style=ToolButtonTextBesideIcon
    palette_override=true

    [Qt]
    font="Sans,11,-1,5,50,0,0,0,0,0"
    doubleClickInterval=400
    style=Fusion
    wheelScrollLines=3

    [Screensaver]
    lock_command=${pkgs.coreutils}/bin/true
  '';

  # One panel at the bottom, as on Lubuntu (based on lxqt-panel's
  # panel.conf), a bit larger than the default: quick-launch buttons for
  # all classroom apps instead of "Drop application icons here".
  # lxqt-panel's Nix wrapper puts the package's own panel.conf before
  # /etc/xdg, so a system-wide file cannot change it. Only the user's own
  # ~/.config/lxqt/panel.conf comes first: it is copied there at every boot
  # (which also undoes any changes a pupil made to the panel).
  environment.etc."cdj/lxqt-panel.conf".text = ''
    [General]
    __userfile__=true
    panels=panel1

    [panel1]
    plugins=fancymenu,desktopswitch,quicklaunch,taskbar,statusnotifier,tray,mount,volume,version,worldclock,showdesktop
    position=Bottom
    desktop=0
    panelSize=44
    iconSize=32

    [quicklaunch]
    type=quicklaunch
    alignment=Left
    ${quicklaunch}

    [fancymenu]
    type=fancymenu
    alignment=Left
    filterClear=true
    autoSel=true
    autoSelDelay=150

    [desktopswitch]
    type=desktopswitch

    [taskbar]
    type=taskbar
    buttonWidth=220
    closeOnMiddleClick=true
    groupingEnabled=false

    [mount]
    type=mount

    [version]
    type=customcommand
    alignment=Right
    command=/run/current-system/sw/bin/cdj-version-text
    runWithBash=false
    repeat=true
    repeatTimer=10

    [worldclock]
    type=worldclock

    [volume]
    device=0
    type=volume

    [showdesktop]
    alignment=Right
    type=showdesktop

    [statusnotifier]
    alignment=Right
    type=statusnotifier

    [tray]
    type=tray
  '';
  # The pupil's own LXQt settings are reset at every boot: the files in
  # ~/.config/lxqt come before every system-wide default (and LXQt writes
  # some there itself, e.g. the window manager it picked at the first login).
  # This also undoes anything a pupil changed in the panel or appearance.
  # Screen off after 5 minutes without use (on mains and on battery).
  # lxqt-powermanagement takes over X's own screen timers (sets them to 0)
  # and turns the screen off with "monitorOffCommand", which LXQt does not
  # set by default, so without it the screen never switches off.
  # Power button (short press): only the question "shut down? Ja/Nee"
  # (lxqt-leave --shutdown, a global shortcut below) instead of shutting
  # down at once (LXQt's default; easy to press by accident). The power
  # manager's own action is "nothing" (-1), and logind ignores the button
  # (otherwise it shuts down whenever LXQt's power manager does not hold
  # the button, e.g. before login). Holding it 4+ seconds still forces the
  # laptop off (BIOS).
  environment.etc."cdj/lxqt-lxqt-powermanagement.conf".text = ''
    [General]
    __userfile__=true
    enableBatteryWatcher=true
    enableIdlenessWatcher=true
    enableLidWatcher=true
    monitorIdlenessACTime=00:05:00
    monitorIdlenessBatteryTime=00:05:00
    runCheckLevel=1
    powerKeyAction=-1
  '';
  services.logind.settings.Login.HandlePowerKey = "ignore";
  environment.etc."cdj/lxqt-power.conf".text = ''
    [General]
    __userfile__=true
    monitorOffCommand=${pkgs.xset}/bin/xset dpms force off
  '';
  environment.etc."cdj/lxqt-session.conf".text = userFile config.environment.etc."xdg/lxqt/session.conf".text;
  environment.etc."cdj/lxqt-lxqt.conf".text = userFile config.environment.etc."xdg/lxqt/lxqt.conf".text;
  # Zed: no AI features (agent, edit predictions, sign-in for AI), no
  # telemetry, dark theme. Reset at every boot like the LXQt settings, so the
  # choices in Zed's welcome screen (shown once per laptop) do not matter.
  environment.etc."cdj/zed-settings.json".text = builtins.toJSON {
    disable_ai = true;
    telemetry = { diagnostics = false; metrics = false; };
    auto_update = false;
    theme = { mode = "dark"; light = "One Light"; dark = "One Dark"; };
  };
  # Desktop (pcmanfm-qt): CoderDojo wallpaper (assets/wallpaper.png, made by
  # scripts/make-wallpaper.py) and 64px icons (48px on small screens). The
  # icon size, margins and cell width
  # (@...@) are filled in at every start by desktop-layout.sh, from the
  # screen size, so the icon row lands centred under the star.
  environment.etc."cdj/pcmanfm-settings.conf".text = ''
    [Desktop]
    BgColor=#0069ff
    DesktopIconSize=@ICON@
    DesktopShortcuts=Home, Trash, Computer, Network
    FgColor=#ffffff
    Font="Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
    ShadowColor=#000000
    Wallpaper=${../assets/wallpaper.png}
    WallpaperMode=zoom
    WorkAreaMargins=@LEFT@, @TOP@, 12, @BOTTOM@
    DesktopCellMargins=@Size(@CELLX@ 1)

    [System]
    Terminal=qterminal
    SuCommand=lxqt-sudo %s

    [Volume]
    AutoRun=true
    MountOnStartup=true
    MountRemovable=true
  '';

  systemd.services.cdj-ninja-lxqt = {
    description = "Reset the pupil's LXQt settings";
    wantedBy = [ "display-manager.service" ];
    before = [ "display-manager.service" ];
    serviceConfig.Type = "oneshot";
    script = ''
      install -d -o ninja -g users /home/ninja/.config /home/ninja/.config/lxqt
      for f in session lxqt panel power lxqt-powermanagement; do
        install -m 644 -o ninja -g users /etc/cdj/lxqt-$f.conf /home/ninja/.config/lxqt/$f.conf
      done
      # Screen size (WxH), from the graphics driver (wait max. 10 s for it).
      size=1920x1080
      for _ in $(seq 20); do
        m=$(cat /sys/class/drm/card*-eDP-*/modes /sys/class/drm/card*-LVDS-*/modes 2>/dev/null | head -1 || true)
        [ -n "$m" ] && { size=$m; break; }
        sleep 0.5
      done
      h=''${size#*x}; h=''${h%%[^0-9]*}
      # Small screens (less than 900 pixels high, e.g. the EliteBook's
      # 1366x768): everything a bit smaller (the desktop icons: see
      # desktop-layout.sh). The title bars: xfwm4's normal theme instead of
      # the large one, in the pupil's own xfconf settings.
      xfwm=/home/ninja/.config/xfce4/xfconf/xfce-perchannel-xml
      if [ "$h" -lt 900 ]; then
        sed -i 's/^panelSize=44$/panelSize=36/; s/^iconSize=32$/iconSize=24/' /home/ninja/.config/lxqt/panel.conf
        sed -i 's/^font="Sans,11,/font="Sans,10,/' /home/ninja/.config/lxqt/lxqt.conf
        # All desktop programs' text 20% smaller: Xft.dpi 77 in ~/.Xresources
        # (loaded by the X session before any program starts; LXQt's own
        # "dpi" in session.conf is not passed on). Chrome never goes below
        # 100%, so the web apps stay as they are.
        echo "Xft.dpi: 77" > /home/ninja/.Xresources
        chown ninja:users /home/ninja/.Xresources
        install -d -o ninja -g users /home/ninja/.config/xfce4 /home/ninja/.config/xfce4/xfconf $xfwm
        install -m 644 -o ninja -g users /etc/cdj/xfwm4-small.xml $xfwm/xfwm4.xml
      else
        rm -f $xfwm/xfwm4.xml /home/ninja/.Xresources
      fi
      # Desktop folder (Dutch name; normally made at the first login).
      as_ninja() { ${pkgs.util-linux}/bin/runuser -u ninja -- env HOME=/home/ninja LANG=nl_BE.UTF-8 "$@"; }
      as_ninja ${pkgs.xdg-user-dirs}/bin/xdg-user-dirs-update
      desk=$(as_ninja ${pkgs.xdg-user-dirs}/bin/xdg-user-dir DESKTOP)
      # Downloads and Documenten under "Locaties" in the file manager
      # (pcmanfm-qt shows the GTK bookmarks there; by default only the home
      # folder and the desktop). Only added when missing: the pupil's own
      # bookmarks stay.
      marks=/home/ninja/.config/gtk-3.0/bookmarks
      install -d -o ninja -g users /home/ninja/.config/gtk-3.0
      for d in DOWNLOAD DOCUMENTS; do
        dir=$(as_ninja ${pkgs.xdg-user-dirs}/bin/xdg-user-dir $d)
        if [ "$dir" != /home/ninja ] && ! grep -qs "^file://$dir\( \|$\)" $marks; then
          echo "file://$dir" >> $marks
        fi
      done
      [ -f $marks ] && chown ninja:users $marks
      # Desktop launchers (fresh copies, so names and icons are right).
      ${lib.concatMapStrings (i: ''
        install -m 755 -o ninja -g users ${apps}/${i.from} "$desk/${i.file}"
      '') (desktopColumn ++ desktopRow)}
      # Older names (Chrome's own desktop shortcuts, older TurboWarp icons;
      # TurboWarp is no longer on the desktop, MicroBlocks took its place).
      rm -f "$desk"/chrome-*-Default.desktop "$desk/TurboWarp.desktop" \
        "$desk/org.turbowarp.TurboWarp.desktop"
      ${webAppNames}
      # Desktop: wallpaper, the column and the row of app icons centred
      # under the star (order as arranged on the first laptop).
      pcm=/home/ninja/.config/pcmanfm-qt/lxqt
      install -d -o ninja -g users /home/ninja/.config/pcmanfm-qt $pcm
      CDJ_SCREEN=$size ${pkgs.bash}/bin/bash ${./desktop-layout.sh} /etc/cdj/pcmanfm-settings.conf $pcm \
        ${fileNames desktopColumn} -- ${fileNames desktopRow}
      # Small screens (dpi 77, above): the icon names keep their pixel size
      # (11 pt at 96 dpi = 13.7 pt at 77 dpi), as desktop-layout.sh expects.
      if [ "$h" -lt 900 ]; then
        sed -i 's/^Font="Sans,11,/Font="Sans,13.7,/' $pcm/settings.conf
      fi
      chown ninja:users $pcm/settings.conf $pcm/desktop-items-0.conf

      # Zed: AI features and telemetry off.
      install -d -o ninja -g users /home/ninja/.config/zed
      install -m 644 -o ninja -g users /etc/cdj/zed-settings.json /home/ninja/.config/zed/settings.json
      # Windows key opens the menu (as on Lubuntu); LXQt only binds Alt+F1.
      # This file is filled by LXQt itself, so only add the key if missing.
      keys=/home/ninja/.config/lxqt/globalkeyshortcuts.conf
      if ! grep -qs '^\[Super_L\.' $keys; then
        printf '\n[Super_L.1000]\nComment=Show/hide main menu\nEnabled=true\npath=/panel/fancymenu/show_hide\n' >> $keys
        chown ninja:users $keys
      fi
      # Power button: shut down after "Ja" (see powerKeyAction above).
      # Exactly one entry for the key: LXQt's own older default (written
      # into this file when it was first made) was there too on some
      # laptops, and there the power button did nothing. So at every start
      # all power button entries are removed and ours is added.
      if [ -f $keys ]; then
        ${pkgs.gawk}/bin/awk '/^\[/ { skip = ($0 ~ /^\[XF86PowerOff\./) } !skip' $keys > $keys.new
        mv $keys.new $keys
      fi
      printf '[XF86PowerOff.1002]\nComment=Shut down (asks first)\nEnabled=true\nExec=lxqt-leave, --shutdown\n\n' >> $keys
      chown ninja:users $keys
      # Ctrl+Alt+T: a terminal (as on Lubuntu; LXQt has no default for it).
      if ! grep -qs '^\[Control%2BAlt%2BT\.' $keys; then
        printf '\n[Control%%2BAlt%%2BT.1003]\nComment=Terminal\nEnabled=true\nExec=qterminal\n' >> $keys
        chown ninja:users $keys
      fi
      # Ctrl+Alt+Del: the Leave window (shut down, restart, ...).
      if ! grep -qs '^\[Control%2BAlt%2BDelete\.' $keys; then
        printf '\n[Control%%2BAlt%%2BDelete.1001]\nComment=Leave\nEnabled=true\nExec=lxqt-leave\n' >> $keys
        chown ninja:users $keys
      fi
      # Brightness keys, on models that need it (see cdj-brightness above).
      if [ -e /etc/cdj/brightness-keys ] && ! grep -qs '^\[XF86MonBrightnessUp\.' $keys; then
        printf '\n[XF86MonBrightnessUp.1004]\nComment=Brightness up\nEnabled=true\nExec=cdj-brightness, up\n' >> $keys
        printf '\n[XF86MonBrightnessDown.1005]\nComment=Brightness down\nEnabled=true\nExec=cdj-brightness, down\n' >> $keys
        chown ninja:users $keys
      fi
    '';
  };

  # The pupil (group video) may change the screen brightness (cdj-brightness).
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="backlight", RUN+="${pkgs.coreutils}/bin/chgrp video /sys/class/backlight/%k/brightness", RUN+="${pkgs.coreutils}/bin/chmod g+w /sys/class/backlight/%k/brightness"
  '';
  users.users.ninja.extraGroups = [ "video" ];

  # Flatpak is only used for TurboWarp (not packaged in nixpkgs).
  services.flatpak = {
    enable = true;
    packages = [ "org.turbowarp.TurboWarp" ];
    # No automatic updates; scripts/update-laptops.sh updates it.
    update.auto.enable = false;
  };
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gtk ];
    config.common.default = "*";
  };

  systemd.paths.cdj-webapp-names = {
    wantedBy = [ "multi-user.target" ];
    pathConfig.PathChanged = [ "/home/ninja/.local/share/applications" ];
  };
  systemd.services.cdj-webapp-names = {
    description = "Proper names for Chrome's web app launchers";
    serviceConfig.Type = "oneshot";
    script = "${webAppNames}";
  };
}
