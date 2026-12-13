{
  config,
  lib,
  ...
}: let
  constants = import ./constants.nix;
  inherit (import ./lib.nix) mkCaddyVirtualHost mkCloudflaredIngress;

  exposedServices = config.local.media;
  publicServices = lib.filterAttrs (_: svc: svc.public) exposedServices;

  servicesWithoutSingleUpstream = lib.filterAttrs (_: svc: lib.count (v: v != null) [svc.port svc.socket svc.root] != 1) exposedServices;
  publicNonPortServices = lib.filterAttrs (_: svc: svc.port == null) publicServices;
in {
  options.local.media = lib.mkOption {
    default = {};
    description = "Media service hostnames and exposure settings.";
    type = lib.types.attrsOf (
      lib.types.submodule (
        {
          name,
          config,
          ...
        }: {
          options = {
            host = lib.mkOption {
              type = lib.types.str;
              default = name;
              description = "Local DNS label for this service.";
            };

            port = lib.mkOption {
              type = lib.types.nullOr lib.types.port;
              default = null;
              description = "Service port to expose through Caddy and optional Cloudflare Tunnel.";
            };

            socket = lib.mkOption {
              type = lib.types.nullOr lib.types.path;
              default = null;
              description = "Unix socket Caddy proxies to instead of port. Not available to public services.";
            };

            root = lib.mkOption {
              type = lib.types.nullOr lib.types.path;
              default = null;
              description = "Directory Caddy serves as static files instead of proxying. Not available to public services.";
            };

            auth = lib.mkOption {
              type = lib.types.bool;
              default = true;
              description = ''
                Whether this Caddy route requires an authenticated direct Tailscale connection.
                Set to false only for services that own their own authentication.
              '';
            };

            public = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Whether this service should also be exposed through Cloudflare Tunnel.";
            };

            extraProxyConfig = lib.mkOption {
              type = lib.types.lines;
              default = "";
              description = "Extra Caddy reverse_proxy configuration for this service.";
            };

            domain = lib.mkOption {
              type = lib.types.str;
              default = "${config.host}.${constants.network.domain}";
              readOnly = true;
              description = "Computed domain for this service.";
            };
          };
        }
      )
    );
  };

  config = {
    assertions = [
      {
        assertion = servicesWithoutSingleUpstream == {};
        message = "Every local.media.<name> service must define exactly one of port, socket, or root: ${builtins.concatStringsSep ", " (builtins.attrNames servicesWithoutSingleUpstream)}";
      }
      {
        assertion = publicNonPortServices == {};
        message = "Public local.media.<name> services must use port: ${builtins.concatStringsSep ", " (builtins.attrNames publicNonPortServices)}";
      }
    ];

    services.caddy.virtualHosts =
      lib.concatMapAttrs (
        _: svc:
          mkCaddyVirtualHost {
            inherit (svc) domain root;
            upstream =
              if svc.socket != null
              then "unix/${svc.socket}"
              else "localhost:${toString svc.port}";
            inherit (svc) auth;
            inherit (svc) extraProxyConfig;
          }
      )
      exposedServices;

    services.cloudflared.tunnels.${constants.cloudflared.tunnelId}.ingress =
      lib.concatMapAttrs (
        _: svc:
          mkCloudflaredIngress {
            name = svc.host;
            inherit (svc) port;
          }
      )
      publicServices;
  };
}
