{
  config,
  pkgs,
  ...
}: let
  tailnetAddressDirectory = (import ../shared/constants.nix).network.tailnetAddressDirectory;
  adminDirectory = "caddy-admin";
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
            root /run/${tailnetAddressDirectory}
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
