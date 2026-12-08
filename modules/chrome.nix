# Google Chrome (not Chromium) with the classroom web apps force-installed.
{ pkgs, ... }:
let
  # USB ids (decimal, as Chrome policies expect).
  lego = 1684;      # 0x0694
  microbit = 3368;  # 0x0d28

  webApp = url: {
    inherit url;
    default_launch_container = "window";
    # No desktop shortcuts from Chrome: the desktop gets our own icons
    # (desktop.nix); Chrome would rewrite its shortcuts at every start.
    create_desktop_shortcut = false;
  };
in
{
  environment.systemPackages = [
    (pkgs.google-chrome.override {
      # Web Bluetooth is only enabled on Linux with this flag
      # (chrome://flags/#enable-experimental-web-platform-features).
      # Shortcuts created by Chrome also launch through this wrapper.
      # --no-first-run: no welcome questions at the first start (the
      # search engine is set by policy below, so no choice screen either).
      commandLineArgs = "--enable-experimental-web-platform-features --no-default-browser-check --no-first-run";
    })
  ];

  # Chrome locks its profile with a file that contains the computer's name.
  # After a crash, power loss or a renamed laptop, that stale lock makes
  # Chrome refuse to start ("profile in use on another computer") without
  # showing anything. Remove it at login when Chrome is not running.
  system.userActivationScripts.chromeStaleLock.text = ''
    if ! ${pkgs.procps}/bin/pgrep -u "$(id -u)" -x chrome >/dev/null; then
      rm -f "$HOME"/.config/google-chrome/Singleton{Lock,Cookie,Socket}
    fi
  '';

  # Google Chrome reads managed policies from /etc/opt/chrome/policies/managed.
  environment.etc."opt/chrome/policies/managed/classroom.json".text = builtins.toJSON {
    # Works without a Google account; no sign-in, no sync.
    BrowserSignin = 0;
    SyncDisabled = true;
    MetricsReportingEnabled = false;
    PromotionalTabsEnabled = false;
    DefaultBrowserSettingEnabled = false;
    PasswordManagerEnabled = false;
    # No "translate this page?" pop-up (e.g. on MicroBlocks, which says it
    # is English even when set to Dutch); translating an app breaks it.
    TranslateEnabled = false;
    # Search with DuckDuckGo without AI answers. Setting it here also skips
    # Chrome's "choose your search engine" screen.
    DefaultSearchProviderEnabled = true;
    DefaultSearchProviderName = "DuckDuckGo (no AI)";
    DefaultSearchProviderKeyword = "duckduckgo.com";
    DefaultSearchProviderSearchURL = "https://noai.duckduckgo.com/?q={searchTerms}";
    DefaultSearchProviderSuggestURL = "https://noai.duckduckgo.com/ac/?q={searchTerms}&type=list";
    DefaultSearchProviderIconURL = "https://duckduckgo.com/favicon.ico";
    # No "ad privacy" pop-up at the first start (and those ad features off).
    PrivacySandboxPromptEnabled = false;
    PrivacySandboxAdTopicsEnabled = false;
    PrivacySandboxSiteEnabledAdsEnabled = false;
    PrivacySandboxAdMeasurementEnabled = false;

    WebAppInstallForceList = map (a: webApp a.url) (import ./web-apps.nix);

    # Skip the "allow this site to use the device" prompts for known hardware.
    WebUsbAllowDevicesForUrls = [
      {
        devices = [{ vendor_id = microbit; product_id = 516; }];   # 0x0204 DAPLink
        urls = [ "https://makecode.microbit.org" "https://python.microbit.org" "https://createai.microbit.org" ];
      }
      {
        devices = [{ vendor_id = lego; product_id = 8; }];          # 0x0008 SPIKE DFU (firmware update)
        urls = [ "https://spike.legoeducation.com" ];
      }
    ];
    SerialAllowUsbDevicesForUrls = [
      {
        devices = [ { vendor_id = lego; product_id = 9; } { vendor_id = lego; product_id = 16; } ];  # SPIKE hubs
        urls = [ "https://spike.legoeducation.com" ];
      }
      {
        devices = [{ vendor_id = microbit; product_id = 516; }];   # micro:bit (DAPLink)
        urls = [ "https://microblocks.fun" ];
      }
    ];
  };
}
