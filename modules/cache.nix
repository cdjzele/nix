# Local download cache for updates. A new nixpkgs (security updates) means
# 2-4 GB per laptop from cache.nixos.org; at the dojo all laptops did that
# at the same time over the same Wi-Fi, which took very long. Now one laptop
# (cacheHost) keeps a copy of everything downloaded through it, so each file
# comes over the internet only once.
#
# The cache laptop runs nginx as a plain caching proxy for cache.nixos.org.
# No keys or secrets: every package stays signed by cache.nixos.org and each
# laptop still checks that signature, so the cache laptop cannot slip in
# anything else. All laptops (the cache laptop too) try it first; when it is
# off or not on the same network, Nix gives up on it after a few seconds and
# downloads from cache.nixos.org as before.
#
# All laptops can update at the same time (each file is fetched once and
# the others wait for it); the cache laptop must be on (ideally on a
# cable).
{ config, lib, pkgs, ... }:
let
  # A ProBook 650 G5: the newest model (16 GB RAM, SSD).
  cacheHost = "cdj-zele-07";
  port = 8080;
in
{
  nix.settings = {
    # Short wait for the cache laptop when it is not there (the default
    # waits much longer before falling back to cache.nixos.org).
    connect-timeout = 5;
    # A laptop waiting for a file that the cache laptop is still fetching
    # gets no data meanwhile (see proxy_cache_lock below); Nix's default
    # gives up after 5 minutes and then downloads it from the internet
    # itself. Big files (kernel, firmware) take longer on a slow hotspot.
    stalled-download-timeout = 3600;
  };

  # Where the cache laptop is, for cdj-self-update: it looks up the address
  # and gives it to Nix (--option substituters). Not in nix.conf with the
  # name: Nix could not resolve .local names (tested on a ProBook: "Could
  # not resolve host: cdj-zele-07.local", while getent and curl could).
  environment.etc."cdj/cache".text = "${cacheHost}.local ${toString port}\n";

  services.nginx = lib.mkIf (config.networking.hostName == cacheHost) {
    enable = true;
    # Kept up to 90 days, max. 30 GB (a few releases).
    appendHttpConfig = ''
      proxy_cache_path /var/cache/nginx/nix levels=1:2 keys_zone=nix:50m
        max_size=30g inactive=90d use_temp_path=off;
    '';
    virtualHosts.cdj-cache = {
      listen = [{ addr = "0.0.0.0"; inherit port; }];
      locations."/" = {
        proxyPass = "https://cache.nixos.org";
        extraConfig = ''
          proxy_set_header Host cache.nixos.org;
          proxy_ssl_server_name on;
          proxy_cache nix;
          proxy_cache_valid 200 90d;
          proxy_cache_valid 404 1m;
          proxy_ignore_headers Cache-Control Expires Set-Cookie;
          # Laptops asking for the same file at the same time: one download,
          # the others wait for it, so all laptops can update at once. Big
          # files can take long on a slow hotspot: nginx's defaults let
          # another laptop download it again after 5 s (lock_age) and stop
          # waiting after 5 s (lock_timeout).
          proxy_cache_lock on;
          proxy_cache_lock_age 1h;
          proxy_cache_lock_timeout 1h;
          proxy_read_timeout 10m;
        '';
      };
    };
  };
  # nginx looks up cache.nixos.org once, when it starts, and refuses to
  # start without it ("host not found in upstream"). In the library the
  # Wi-Fi is not connected yet at that moment: nginx failed 5 times in a
  # minute, systemd gave up ("Failed to start nginx") and there was no
  # cache. So first wait (as long as it takes) until the name can be found.
  systemd.services.nginx = lib.mkIf (config.networking.hostName == cacheHost) {
    preStart = lib.mkBefore ''
      until ${pkgs.glibc.bin}/bin/getent hosts cache.nixos.org >/dev/null; do sleep 5; done
    '';
    serviceConfig.TimeoutStartSec = "infinity";
  };
  networking.firewall.allowedTCPPorts = lib.mkIf (config.networking.hostName == cacheHost) [ port ];
}
