{
  config,
  lib,
  pkgs,
  ...
}: let
  tailnetAddressDirectory = (import ../../shared/constants.nix).network.tailnetAddressDirectory;
  addressPath = "/run/${tailnetAddressDirectory}";
  localDomains = lib.unique (map (service: service.domain) (lib.attrValues config.local.media));
  rewriteArgs = lib.escapeShellArgs ([addressPath "/var/lib/AdGuardHome/AdGuardHome.yaml"] ++ localDomains);
  rewrites = "${pkgs.nushell}/bin/nu --no-config-file ${./rewrites.nu}";
  port = 3000;
in {
  config = {
    local.media.adguard = {
      inherit port;
    };

    # AdGuard owns port 53 on every address, so resolved would have nowhere to
    # listen: it stays off and /etc/resolv.conf is pinned to AdGuard instead.
    # The host then resolves the local media domains through its own rewrites
    # and everything else through Cloudflare DoH, never the ISP resolver.
    services.resolved.enable = false;
    networking = {
      networkmanager.dns = "none";
      nameservers = ["127.0.0.1"];
    };

    services.adguardhome = {
      enable = true;
      mutableSettings = true;
      settings = {
        # Bind only the admin UI to loopback; DNS remains available on Tailscale.
        http.address = "127.0.0.1:${toString port}";
        dns = {
          bind_hosts = ["0.0.0.0"];
          port = 53;
          upstream_dns = ["https://dns.cloudflare.com/dns-query"];
          bootstrap_dns = [
            "1.1.1.1"
            "1.0.0.1"
          ];
        };
        # Replaces the whole list on every start: blocklists added in the UI are dropped.
        filters = let
          registry = id: name: {
            inherit id name;
            enabled = true;
            url = "https://adguardteam.github.io/HostlistsRegistry/assets/filter_${toString id}.txt";
          };
        in [
          (registry 1 "AdGuard DNS filter")
          (registry 48 "HaGeZi's Pro Blocklist")
          (registry 44 "HaGeZi's Threat Intelligence Feeds")
        ];
      };
    };

    systemd.paths.adguardhome-tailscale-rewrites = {
      wantedBy = ["multi-user.target"];
      pathConfig.PathChanged = addressPath;
    };

    systemd.services.adguardhome-tailscale-rewrites = {
      description = "Check AdGuard Home rewrites against the Tailscale address";
      wantedBy = ["multi-user.target"];
      wants = ["adguardhome.service"];
      after = ["adguardhome.service" "tailnet-address.service"];
      path = [pkgs.systemd];
      serviceConfig.Type = "oneshot";
      script = ''
        ${rewrites} --restart-if-changed ${rewriteArgs}
      '';
    };

    # AdGuard writes its YAML on shutdown; apply rewrites only before startup.
    systemd.services.adguardhome.preStart = lib.mkAfter ''
      ${rewrites} ${rewriteArgs} \
        || echo "AdGuard rewrite update failed; retaining working DNS configuration" >&2
    '';
  };
}
