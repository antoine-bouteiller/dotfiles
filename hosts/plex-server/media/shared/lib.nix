let
  constants = import ./constants.nix;
in {
  # Build a single-entry Cloudflare Tunnel ingress map for a public service.
  # Internal services skip this entirely — they're reachable via the
  # Cloudflare WARP mesh (see ./cloudflare-warp.nix), not the tunnel.
  mkCloudflaredIngress = {
    name,
    port,
  }: {
    "${name}.${constants.network.domain}" = "http://localhost:${toString port}";
  };

  mkCaddyVirtualHost = {
    domain,
    upstream,
    root ? null,
    auth ? false,
    extraProxyConfig ? "",
  }: let
    handler =
      if root != null
      then ''
        root * ${root}
        file_server
      ''
      else if extraProxyConfig != ""
      then ''
        reverse_proxy ${upstream} {
          ${extraProxyConfig}
        }
      ''
      else "reverse_proxy ${upstream}";

    body =
      if auth
      then ''
        route {
          import tailnet_private
          ${handler}
        }
      ''
      else handler;
  in {
    "${domain}" = {
      extraConfig = ''
        tls {
          dns cloudflare {env.CLOUDFLARE_API_TOKEN}
          resolvers 1.1.1.1 8.8.8.8
        }
        ${body}
      '';
      logFormat = ''
        output file ${constants.caddy.logDir}/access-${domain}.log {
          roll_size 10MiB
          roll_keep 3
        }
      '';
    };
  };
}
