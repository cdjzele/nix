# LXQt desktop (as on Lubuntu), auto-login as "ninja", TurboWarp via Flathub.
{ config, lib, pkgs, ... }:
let
  # Mark a config file as the user's own (LXQt writes this marker itself).
  userFile = builtins.replaceStrings [ "[General]\n" ] [ "[General]\n__userfile__=true\n" ];

  # Buttons in the bottom bar. Chrome creates the web apps' launchers itself,
  # in the pupil's home (ids: see ~/.local/share/applications on a laptop).
  # A button whose file does not exist yet (before Chrome's first start) is
  # simply not shown.
  apps = "/run/current-system/sw/share/applications";
  # The web apps force-installed by Chrome (chrome.nix), with the names shown
  # under their icons (Chrome takes the website's name, e.g.
  # "scratch.mit.edu/projects/editor/").
  webApps = [
    { id = "hoiikmppipjhjfaalhmpnmhffgbgpcnf"; name = "SPIKE"; }
    { id = "mcmafngehdlkdbalhhjdclldacchajan"; name = "MakeCode"; }
    { id = "acinfnmkbgebpkcmdajillkigindgodg"; name = "Scratch"; }
    { id = "onhfehddncknibfjfiainpjlopimgabj"; name = "Delightex"; }
    { id = "opiniemdapoofafkdlicdfoeepffdncf"; name = "ViKiD"; }
  ];
  chromeApp = id: "/home/ninja/.local/share/applications/chrome-${id}-Default.desktop";
  launchers = [
    "${apps}/google-chrome.desktop"
    "${apps}/pcmanfm-qt.desktop"
  ] ++ map (a: chromeApp a.id) webApps ++ [
    "/var/lib/flatpak/exports/share/applications/org.turbowarp.TurboWarp.desktop"
    "${apps}/dev.zed.Zed.desktop"
  ];
  # Desktop icons in one row under the logo, left to right (file names in
  # ~/Bureaublad; the Chrome ones are created by Chrome).
  desktopRow = map (a: "chrome-${a.id}-Default.desktop") [
    (lib.elemAt webApps 4)  # ViKiD
    (lib.elemAt webApps 0)  # SPIKE
    (lib.elemAt webApps 1)  # MakeCode
  ] ++ [ "TurboWarp.desktop" ] ++ map (a: "chrome-${a.id}-Default.desktop") [
    (lib.elemAt webApps 2)  # Scratch
    (lib.elemAt webApps 3)  # Delightex
  ];
  quicklaunch = lib.concatStrings (lib.imap1
    (i: f: "apps\\${toString i}\\desktop=${f}\n") launchers)
    + "apps\\size=${toString (lib.length launchers)}";
in
{
  services.xserver.enable = true;
  services.xserver.desktopManager.lxqt.enable = true;
  services.xserver.displayManager.lightdm.enable = true;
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
    xdg-user-dirs
    papirus-icon-theme
    xfwm4
    zed-editor   # text/code editor (needs a Vulkan GPU driver)
  ];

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

  # System-wide LXQt defaults in /etc/xdg (used where the LXQt packages ship
  # no default of their own in etc/xdg).
  # Based on lxqt-session's session.conf, plus the window manager.
  environment.etc."xdg/lxqt/session.conf".text = ''
    [General]
    leave_confirmation=true
    window_manager=xfwm4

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

  # Based on lxqt-session's lxqt.conf: only the icon theme is changed.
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
    plugins=fancymenu,desktopswitch,quicklaunch,taskbar,statusnotifier,tray,mount,volume,worldclock,showdesktop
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
  environment.etc."cdj/lxqt-lxqt-powermanagement.conf".text = ''
    [General]
    __userfile__=true
    enableBatteryWatcher=true
    enableIdlenessWatcher=true
    enableLidWatcher=true
    monitorIdlenessACTime=00:05:00
    monitorIdlenessBatteryTime=00:05:00
    runCheckLevel=1
  '';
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
  # scripts/make-wallpaper.py) and 64px icons. pcmanfm-qt snaps icons to a
  # grid (114px wide, about 126px high) that starts at the work area margins,
  # so at boot the margins are chosen (from the screen size) such that a
  # grid column and row fall exactly in the middle under the star; @LEFT@/@TOP@ are
  # filled in by the boot service below.
  environment.etc."cdj/pcmanfm-settings.conf".text = ''
    [Desktop]
    BgColor=#0069ff
    DesktopIconSize=64
    DesktopShortcuts=Home, Trash, Computer, Network
    FgColor=#ffffff
    Font="Sans,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1,,0,0"
    ShadowColor=#000000
    Wallpaper=${../assets/wallpaper.png}
    WallpaperMode=zoom
    WorkAreaMargins=@LEFT@, @TOP@, 12, 12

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
      # Proper names for Chrome's web app launchers (menu, bar, desktop).
      ${lib.concatMapStrings (a: ''
        for f in /home/ninja/.local/share/applications/chrome-${a.id}-Default.desktop \
                 /home/ninja/*/chrome-${a.id}-Default.desktop; do
          if [ -f "$f" ]; then sed -i 's/^Name=.*/Name=${a.name}/' "$f"; fi
        done
      '') webApps}
      # Desktop: wallpaper, and the app icons in a row centred under the
      # star (order as arranged on the first laptop).
      size=1920x1080
      for i in $(seq 20); do   # wait (max. 10 s) for the graphics driver
        m=$(cat /sys/class/drm/card*-eDP-*/modes /sys/class/drm/card*-LVDS-*/modes 2>/dev/null | head -1)
        [ -n "$m" ] && { size=$m; break; }
        sleep 0.5
      done
      W=''${size%x*} H=''${size#*x}
      H=''${H%%[^0-9]*}
      # The 1920x1080 wallpaper is zoomed to fill the screen (scale s/1000);
      # its star ends at y=738. Icon row 40px below it (above the panel).
      s=$(( W * 1000 / 1920 > H * 1000 / 1080 ? W * 1000 / 1920 : H * 1000 / 1080 ))
      y=$(( H / 2 + (738 - 540) * s / 1000 + 40 ))
      # Icons in every second column (228px apart), so the middle of the
      # screen must be the middle of a column.
      left=$(( (W / 2 - 57) % 114 )); if [ $left -lt 12 ]; then left=$(( left + 114 )); fi
      # Row height: pcmanfm-qt starts from 136px; it shrinks the rows when
      # that makes room for one more row, otherwise it spreads the space left
      # at the bottom over the rows (DesktopWindow::updateItemDelegate;
      # checked against 6 measurements on the Dell). So it depends on the
      # top margin: try margins and take the one with a row starting closest
      # to y (above y counts double) that still fits above the panel.
      best=999 top=12 rowh=136 rowtop=$y
      for t in $(seq 12 220); do
        a=$(( H - 44 - t - 12 )); n=$(( a / 136 )); g=$(( a % 136 ))
        sub=$(( (136 - g + 2 * n + 1) / (2 * n + 2) ))
        if [ $sub -le 6 ]; then c=$(( 136 - 2 * sub )); else c=$(( 136 + 2 * (g / n / 2) )); fi
        for rt in $(( t + (y - t) / c * c )) $(( t + (y - t) / c * c + c )); do
          d=$(( rt - y )); if [ $d -lt 0 ]; then d=$(( -2 * d )); fi
          if [ $(( rt + c )) -gt $(( H - 44 - 12 )) ]; then continue; fi
          if [ $d -lt $best ]; then best=$d top=$t rowh=$c rowtop=$rt; fi
        done
      done
      y=$(( rowtop + rowh / 2 ))   # middle of that row (positions snap)
      pcm=/home/ninja/.config/pcmanfm-qt/lxqt
      install -d -o ninja -g users /home/ninja/.config/pcmanfm-qt $pcm
      sed "s/@LEFT@/$left/; s/@TOP@/$top/" /etc/cdj/pcmanfm-settings.conf > $pcm/settings.conf
      x=$(( W / 2 - 5 * 114 ))   # middle of the cells (positions snap)
      : > $pcm/desktop-items-0.conf
      for f in ${lib.concatMapStringsSep " " (n: lib.escapeShellArg n) desktopRow}; do
        printf '[%s]\npos=@Point(%d %d)\n\n' "$f" $x $y >> $pcm/desktop-items-0.conf
        x=$(( x + 228 ))
      done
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
    '';
  };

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

  # Put a TurboWarp icon on every user's desktop. The Chrome web app icons
  # are created by Chrome itself (see chrome.nix).
  system.userActivationScripts.turbowarpDesktopIcon.text = ''
    src=/var/lib/flatpak/exports/share/applications/org.turbowarp.TurboWarp.desktop
    if [ -e "$src" ]; then
      desk="$(${pkgs.xdg-user-dirs}/bin/xdg-user-dir DESKTOP)"
      mkdir -p "$desk"
      install -m 755 "$src" "$desk/TurboWarp.desktop"
    fi
  '';
}
