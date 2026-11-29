_: let
  constants = import ../shared/constants.nix;
in {
  services.plex = {
    enable = true;
    dataDir = constants.plex.dataDir;
    openFirewall = false;
  };

  networking.firewall.allowedTCPPorts = [constants.plex.port];

  systemd.services.plex.serviceConfig.ReadOnlyPaths = ["${constants.paths.mediaDir}/library"];

  systemd.tmpfiles.rules = [
    "d '${constants.paths.mediaDir}/library'        0775 ${constants.libraryOwner.user} ${constants.libraryOwner.group} - -"
    "d '${constants.paths.mediaDir}/library/movies' 0775 ${constants.libraryOwner.user} ${constants.libraryOwner.group} - -"
    "d '${constants.paths.mediaDir}/library/tv'     0775 ${constants.libraryOwner.user} ${constants.libraryOwner.group} - -"
    "d '${constants.paths.mediaDir}/transcode'      0775 ${constants.libraryOwner.user} ${constants.libraryOwner.group} - -"
  ];

  users.users.plex.extraGroups = [constants.libraryOwner.group];
}
