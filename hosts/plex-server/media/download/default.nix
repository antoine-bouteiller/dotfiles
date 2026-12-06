{
  config,
  lib,
  ...
}: {
  imports = [
    ./byparr.nix
    ./gluetun.nix
    ./qbittorrent.nix
  ];

  # This bundle owns the container runtime shared by its containers.
  virtualisation.podman = {
    enable = true;
    autoPrune.enable = true;
  };
  virtualisation.oci-containers.backend = "podman";

  # Host DNS is AdGuard on 127.0.0.1; image pulls fail if containers start first.
  systemd.services = lib.mapAttrs' (_: container:
    lib.nameValuePair container.serviceName {
      wants = ["adguardhome.service"];
      after = ["adguardhome.service"];
    })
  config.virtualisation.oci-containers.containers;
}
