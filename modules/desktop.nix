# Lightweight XFCE desktop, auto-login as "ninja", TurboWarp via Flathub.
{ pkgs, ... }:
{
  services.xserver.enable = true;
  services.xserver.desktopManager.xfce.enable = true;
  # No screensaver: it locks the screen, and "ninja" has no password to
  # unlock it with. The screen still switches off when idle.
  services.xserver.desktopManager.xfce.enableScreensaver = false;
  services.xserver.displayManager.lightdm.enable = true;

  services.displayManager.autoLogin = {
    enable = true;
    user = "ninja";
  };

  # Keep XFCE minimal.
  environment.xfce.excludePackages = with pkgs; [
    parole
    ristretto
    xfce4-taskmanager
  ];

  environment.systemPackages = with pkgs; [
    xdg-user-dirs
  ];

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
