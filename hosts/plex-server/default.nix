{
  config,
  globals,
  host,
  pkgs,
  ...
}: let
  inherit (host) user;
in {
  imports = [
    ../base-nixos.nix
    ./media
    ./hardware-configuration.nix
  ];

  flakePath = "${config.users.users.${user}.home}/nixconfig";

  # Headless and rebooting it remotely is risky.
  local.nixos.activation = "switch";

  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Auto upgrade
  autoUpgrade = {
    enable = true;
    sshKeyPath = "${config.users.users.${user}.home}/.ssh/id_ed25519";
  };

  environment.systemPackages = with pkgs; [
    lm_sensors
  ];

  system.stateVersion = "26.11";

  # Security
  security.polkit.enable = true;

  environment.etc."sysconfig/lm_sensors".text = ''
    HWMON_MODULES="coretemp nct6775"
  '';

  # Secrets
  sops = {
    defaultSopsFile = ../../secrets/media.yaml;
    defaultSopsFormat = "yaml";
  };

  # Users
  users.users.${user} = {
    extraGroups = ["media"];
    openssh.authorizedKeys.keys = globals.sshKeys;
  };
  users.groups.media = {};

  # Journald
  services.journald.settings.Journal = {
    MaxRetentionSec = "1week";
    MaxFileSec = "1day";
  };

  # Early OOM killer — prefers killing Nix rebuild processes over media services
  services.earlyoom = {
    enable = true;
    extraArgs = [
      "--prefer"
      "^(nix|nix-daemon|nix-build|nixos-rebuild|home-manager)$"
      "--avoid"
      "^(sshd|systemd|init|postgres|pgbouncer|plex|immich-.*)$"
    ];
  };

  systemd.services.nix-daemon.serviceConfig.MemoryMax = "2G";
}
