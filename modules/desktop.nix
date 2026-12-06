# LXQt desktop (as on Lubuntu), auto-login as "ninja", TurboWarp via Flathub.
{ pkgs, ... }:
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
  ];
  programs.nm-applet.enable = true;

  # System-wide LXQt defaults (/etc/xdg comes before the built-in defaults;
  # a user's own changes in ~/.config/lxqt still win).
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

  # Based on lxqt-panel's panel.conf: quick-launch buttons for Chrome and
  # the file manager instead of an empty "Drop application icons here".
  environment.etc."xdg/lxqt/panel.conf".text = ''
    panels=panel1

    [panel1]
    plugins=fancymenu,desktopswitch,quicklaunch,taskbar,statusnotifier,tray,mount,volume,worldclock,showdesktop
    position=Bottom
    desktop=0

    [fancymenu]
    type=fancymenu
    alignment=Left
    filterClear=true
    autoSel=true
    autoSelDelay=150

    [desktopswitch]
    type=desktopswitch

    [quicklaunch]
    type=quicklaunch
    alignment=Left
    apps\1\desktop=/run/current-system/sw/share/applications/google-chrome.desktop
    apps\2\desktop=/run/current-system/sw/share/applications/pcmanfm-qt.desktop
    apps\size=2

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

  # Flatpak is only used for TurboWarp (not packaged in nixpkgs).
  services.flatpak = {
    enable = true;
    packages = [ "org.turbowarp.TurboWarp" ];
    update.auto = {
      enable = true;
      onCalendar = "weekly";
    };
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
