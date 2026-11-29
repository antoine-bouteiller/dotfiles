{config, ...}: let
  constants = import ../shared/constants.nix;
  inherit (config.local.media.immich) domain;
in {
  services.immich = {
    enable = true;
    mediaLocation = "${constants.paths.mediaDir}/immich";

    # Trust Caddy on loopback so Immich can use forwarded client IPs.
    environment.IMMICH_TRUSTED_PROXIES = "127.0.0.1,::1";

    database = {
      enable = true;
      createDB = false;
      host = "/run/postgresql";
      port = 5432;
      name = "immich";
      user = "immich";
    };
  };

  services.immich-public-proxy = {
    enable = true;
    immichUrl = "http://localhost:${toString config.services.immich.port}";
    publicBaseUrl = "https://${domain}";
    port = constants.immichPublicProxy.port;
    settings.ipp = {
      allowDownload = 1;
      showHomePage = false;
    };
  };

  local.media.immich = {
    host = "photo";
    auth = false;
    port = config.services.immich.port;
    extraProxyConfig = ''
      header_up X-Forwarded-For {client_ip}
    '';
  };

  services.cloudflared.tunnels.${constants.cloudflared.tunnelId}.ingress.${domain} = {
    service = "https://localhost:443";
    originRequest.originServerName = domain;
  };

  services.caddy.virtualHosts.${domain} = {
    extraConfig = ''
      @share path /share/* /s/*
      handle @share {
        reverse_proxy localhost:${toString constants.immichPublicProxy.port}
      }

      # Access does not decode escaped separators before matching.
      @ambiguousPath expression `{http.request.orig_uri}.matches('(?i)^[^?]*(%2f|%5c|\\\\)')`
      respond @ambiguousPath 404
    '';
    logFormat = ''
      format filter {
        request>headers>Cf-Access-Client-Id delete
        request>headers>Cf-Access-Client-Secret delete
        request>headers>Cf-Access-Jwt-Assertion delete
      }
    '';
  };

  systemd.services.immich-server.serviceConfig = {
    IPAddressDeny = "any";
    IPAddressAllow = "localhost";
  };

  systemd.services.immich-public-proxy.serviceConfig = {
    IPAddressDeny = "any";
    IPAddressAllow = "localhost";
  };

  systemd.services.immich-machine-learning = {
    serviceConfig = {
      MemoryMax = "3G";
      MemorySwapMax = "0B";
    };
  };
}
