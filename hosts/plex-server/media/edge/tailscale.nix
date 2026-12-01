{
  config,
  lib,
  pkgs,
  ...
}: let
  tailnetAddressDirectory = (import ../shared/constants.nix).network.tailnetAddressDirectory;
in {
  # One-time bootstrap after first deploy:
  #   sudo tailscale up
  #
  # Then configure Tailscale DNS in the admin console:
  #   - Add a restricted nameserver for the public media domain.
  #   - Use this host's `tailscale ip -4` address as the nameserver.
  local.nixos.tailscale.enable = true;

  # Keep tailnet DNS enabled globally, but do not install it on this IPv4-only host.
  services.tailscale.extraSetFlags = [
    "--netfilter-mode=nodivert"
    "--accept-dns=false"
  ];

  networking.firewall.interfaces.${config.services.tailscale.interfaceName} = {
    allowedTCPPorts = [
      53
      80
      443
    ];
    allowedUDPPorts = [53];
  };

  systemd.services.tailnet-address = {
    description = "Publish the current Tailscale IPv4 address";
    after = ["tailscaled.service"];
    path = [pkgs.coreutils];

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "10s";
      RuntimeDirectory = [tailnetAddressDirectory];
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

  systemd.timers.tailnet-address = {
    wantedBy = ["timers.target"];
    timerConfig = {
      OnBootSec = "1s";
      OnActiveSec = "30s";
      OnUnitActiveSec = "5min";
      AccuracySec = "1s";
    };
  };

  systemd.network.wait-online.enable = false;
  boot.initrd.systemd.network.wait-online.enable = false;
}
