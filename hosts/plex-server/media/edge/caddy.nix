{
  config,
  lib,
  pkgs,
  ...
}: let
  adminDirectory = "caddy-admin";
  tailnetDirectory = "caddy-tailnet";
in {
  sops.secrets."caddy/cloudflare_token" = {
    key = "cloudflare_token";
  };

  sops.templates."caddy-cloudflare.env" = {
    content = ''
      CLOUDFLARE_API_TOKEN=${config.sops.placeholder."caddy/cloudflare_token"}
    '';
    owner = "caddy";
  };

  systemd.services.caddy.serviceConfig = {
    EnvironmentFile = [config.sops.templates."caddy-cloudflare.env".path];
    RuntimeDirectory = [adminDirectory];
    RuntimeDirectoryMode = "0700";
  };

  systemd.services.caddy-tailnet-address = {
    description = "Publish Caddy's current Tailscale IPv4 address";
    after = ["tailscaled.service"];
    path = [pkgs.coreutils];

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "10s";
      RuntimeDirectory = [tailnetDirectory];
      RuntimeDirectoryMode = "0755";
      RuntimeDirectoryPreserve = "yes";
    };

    script = ''
      ip=$(timeout -k 1s 5s ${lib.getExe config.services.tailscale.package} ip -4) || ip=
      range='^100\.(6[4-9]|[7-9][0-9]|1[01][0-9]|12[0-7])(\.(0|[1-9][0-9]?|1[0-9]{2}|2[0-4][0-9]|25[0-5])){2}$'
      if [[ ! $ip =~ $range ]]; then
        rm -f -- "''${RUNTIME_DIRECTORY:?}"/*
      elif [[ ! -f "$RUNTIME_DIRECTORY/$ip" ]]; then
        rm -f -- "$RUNTIME_DIRECTORY"/*
        touch -- "$RUNTIME_DIRECTORY/$ip"
      fi
    '';
  };

  systemd.timers.caddy-tailnet-address = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "1s";
      OnUnitActiveSec = "30s";
      AccuracySec = "1s";
    };
  };

  services.caddy = {
    enable = true;
    package = pkgs.callPackage ../../../../pkgs/caddy-with-plugins {};

    globalConfig = ''
      admin unix//run/${adminDirectory}/admin.sock
      servers {
        trusted_proxies static 127.0.0.1/32
        client_ip_headers Cf-Connecting-Ip
      }
    '';

    extraConfig = ''
      (tailnet_private) {
        @notDirectTailnetPeer not {
          remote_ip 100.64.0.0/10
          expression `{http.request.remote.host} != {http.request.local.host}`
          file {
            root /run/${tailnetDirectory}
            try_files {http.request.local.host}
          }
        }
        respond @notDirectTailnetPeer 403
        tailscale_auth
        request_header Tailscale-User {http.auth.user.tailscale_user}
        request_header Tailscale-Login {http.auth.user.tailscale_login}
        request_header Tailscale-Name {http.auth.user.tailscale_name}
        request_header X-Forwarded-For {http.request.remote.host}
      }
    '';
  };
}
