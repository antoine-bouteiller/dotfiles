{config, ...}: {
  sops.secrets."armadarr/encryption_key" = {
    owner = config.services.armadarr.user;
  };

  services.armadarr = {
    enable = true;
    admin.host = config.local.media.armadarr.domain;
    secrets.encryptionKeyFile = config.sops.secrets."armadarr/encryption_key".path;
  };

  local.media.armadarr.socket = builtins.head config.systemd.sockets.armadarr.listenStreams;
}
