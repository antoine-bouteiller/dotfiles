{
  caddy,
  lib,
}: let
  sources = lib.importJSON ./sources.json;
  pkg =
    (caddy.withPlugins {
      plugins = [
        "github.com/caddy-dns/cloudflare@${sources.cloudflarePluginVersion}"
        "github.com/tailscale/caddy-tailscale@${sources.tailscalePluginVersion}"
      ];
      hash = sources.pluginSourcesHash;
    }).overrideAttrs
    (_: {
      doInstallCheck = false;
    });
in
  pkg.overrideAttrs (old: {
    passthru =
      (old.passthru or {})
      // {
        updateScript = ./update.nu;
      };
  })
