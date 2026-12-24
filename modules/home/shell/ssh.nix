{
  config,
  globals,
  pkgs,
  ...
}: {
  home.packages = [pkgs.cloudflared];

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
    includes = [
      "${config.home.homeDirectory}/.ssh/config_external"
    ];
    settings = {
      "*" = {
        SendEnv = [
          "LANG"
          "LC_*"
        ];
        HashKnownHosts = true;
      };
      "ssh.antoinebouteiller.fr" = {
        User = globals.hosts.plex-server.user;
        ProxyCommand = "${pkgs.cloudflared}/bin/cloudflared access ssh --hostname %h";
      };
    };
  };
}
