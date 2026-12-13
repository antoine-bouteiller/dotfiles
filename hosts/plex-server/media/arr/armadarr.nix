{config, ...}: let
  constants = import ../shared/constants.nix;
  inherit (config.local.media.armadarr) domain;
  publicAddress = "127.0.0.1:${toString constants.armadarr.publicPort}";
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
  sops.secrets."armadarr/telegram_token" = {
    key = "telegram/token";
    owner = config.services.armadarr.user;
  };
  sops.secrets."armadarr/telegram_chat_id".key = "telegram/chat_id";

  # The module only takes the chat ID as a plain string; keep it out of the store.
  sops.templates."armadarr-telegram.env".content = ''
    TELEGRAM_CHAT_ID=${config.sops.placeholder."armadarr/telegram_chat_id"}
  '';
  systemd.services.armadarr.serviceConfig.EnvironmentFile = [config.sops.templates."armadarr-telegram.env".path];

  services.armadarr = {
    enable = true;
    group = constants.libraryOwner.group;
    admin.host = domain;
    public = {
      address = publicAddress;
      access = {
        teamDomain = "https://antoine-bouteiller.cloudflareaccess.com";
        audience = "5c74ae882248d67d1c7aac6ea15aa1a28a8bb2dab4d23326bc4542d65c5d5320";
      };
    };
    byparr.enable = true;
    downloadRoot = "${constants.paths.mediaDir}/torrents";
    secrets = {
      encryptionKeyFile = config.sops.secrets."armadarr/encryption_key".path;
      tmdbTokenFile = config.sops.secrets."armadarr/tmdb_api_token".path;
      tvdbApiKeyFile = config.sops.secrets."armadarr/tvdb_api_key".path;
      telegramBotTokenFile = config.sops.secrets."armadarr/telegram_token".path;
    };
  };

  local.media.armadarr = {
    host = "media";
    socket = builtins.head config.systemd.sockets.armadarr.listenStreams;
  };

  services.cloudflared.tunnels.${constants.cloudflared.tunnelId}.ingress.${domain} = "http://${publicAddress}";
}
