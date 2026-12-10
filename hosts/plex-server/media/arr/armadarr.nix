{config, ...}: let
  constants = import ../shared/constants.nix;
in {
  sops.secrets."armadarr/encryption_key" = {
    owner = config.services.armadarr.user;
  };
  sops.secrets."armadarr/tmdb_api_token" = {
    key = "tmdb_api_token";
    owner = config.services.armadarr.user;
  };
  sops.secrets."armadarr/tvdb_api_key" = {
    key = "tvdb_api_key";
    owner = config.services.armadarr.user;
  };

  services.armadarr = {
    enable = true;
    group = constants.libraryOwner.group;
    admin.host = config.local.media.armadarr.domain;
    byparr.enable = true;
    downloadRoot = "${constants.paths.mediaDir}/torrents";
    secrets = {
      encryptionKeyFile = config.sops.secrets."armadarr/encryption_key".path;
      tmdbTokenFile = config.sops.secrets."armadarr/tmdb_api_token".path;
      tvdbApiKeyFile = config.sops.secrets."armadarr/tvdb_api_key".path;
    };
  };

  local.media.armadarr.socket = builtins.head config.systemd.sockets.armadarr.listenStreams;
}
