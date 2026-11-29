{config, ...}: let
  constants = import ../shared/constants.nix;
in {
  services.seerr = {
    enable = true;
    configDir = constants.seerr.dataDir;
  };

  local.media.seerr = {
    host = "media";
    port = config.services.seerr.port;
    auth = false;
    public = true;
  };

  systemd.services.seerr = {
    environment = {
      HOST = "127.0.0.1";
      LOG_LEVEL = "info";
    };
    serviceConfig = {
      CapabilityBoundingSet = "";
      LockPersonality = true;
      PrivateUsers = true;
      ProtectProc = "invisible";
      RestrictAddressFamilies = ["AF_INET" "AF_INET6" "AF_UNIX" "AF_NETLINK"];
      RestrictNamespaces = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = ["@system-service" "~@privileged"];
      UMask = "0077";
    };
  };
}
