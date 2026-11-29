{
  config,
  pkgs,
  ...
}: let
  constants = import ../shared/constants.nix;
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

  systemd.services.caddy.serviceConfig.EnvironmentFile = [
    config.sops.templates."caddy-cloudflare.env".path
  ];

  services.caddy = {
    enable = true;
    package = pkgs.callPackage ../../../../pkgs/caddy-cloudflare {};

    globalConfig = ''
      servers {
        trusted_proxies static 127.0.0.1/32
        client_ip_headers Cf-Connecting-Ip
      }
    '';

    extraConfig = ''
      (auth_proxy) {
        forward_auth localhost:${toString constants.authelia.port} {
          uri /api/authz/forward-auth
          copy_headers Remote-User Remote-Groups Remote-Email Remote-Name
          header_down -Authorization
        }
      }
    '';
  };
}
