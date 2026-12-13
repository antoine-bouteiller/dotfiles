{
  config,
  pkgs,
  ...
}: let
  constants = import ./shared/constants.nix;
  localMedia = config.local.media;
in {
  sops.secrets = {
    "homepage/immich_api_key" = {
      key = "immich_api_key";
      owner = "homepage-dashboard";
    };
  };

  users.users.homepage-dashboard = {
    isSystemUser = true;
    group = "homepage-dashboard";
  };
  users.groups.homepage-dashboard = {};

  services.homepage-dashboard = {
    enable = true;
    # Next.js serves /icons/* from the package's public directory.
    package = pkgs.homepage-dashboard.overrideAttrs (old: {
      postInstall =
        (old.postInstall or "")
        + ''
          install -Dm644 ${./icons/armadarr.svg} $out/share/homepage/public/icons/armadarr.svg
        '';
    });
    allowedHosts = localMedia.dashboard.domain;
    settings = {
      title = "Antoine's Dashboard";
      theme = "dark";
      useEqualHeights = true;
      headerStyle = "clean";
      layout = [
        {
          Utilities = {
            header = false;
            style = "row";
            columns = 2;
          };
        }
        {
          Apps = {
            header = false;
            style = "row";
            columns = 2;
          };
        }
        {
          Infrastructure = {
            header = false;
            style = "row";
            columns = 3;
          };
        }
      ];
    };

    bookmarks = [
      {
        Utilities = [
          {
            Trashguide = [
              {
                icon = "trash-guides.png";
                href = "https://trash-guides.info";
              }
            ];
          }
          {
            Cloudflare = [
              {
                icon = "cloudflare.svg";
                href = "https://dash.cloudflare.com";
              }
            ];
          }
        ];
      }
    ];

    services = [
      {
        Apps = [
          {
            Armadarr = {
              icon = "/icons/armadarr.svg";
              href = "https://${localMedia.armadarr.domain}";
            };
          }
          {
            Plex = {
              icon = "plex.svg";
              href = "https://app.plex.tv";
            };
          }
          {
            Immich = {
              icon = "immich.svg";
              href = "https://${localMedia.immich.domain}";
              widget = {
                type = "immich";
                url = "http://localhost:${toString config.services.immich.port}";
                key = "{{HOMEPAGE_FILE_IMMICH_API_KEY}}";
                version = 2;
              };
            };
          }
        ];
      }
      {
        Infrastructure = [
          {
            Gluetun = {
              icon = "gluetun.png";
              widget = {
                type = "gluetun";
                url = "http://localhost:8000";
                version = 2;
              };
            };
          }
          {
            AdGuard = {
              icon = "adguard-home.svg";
              href = "https://${localMedia.adguard.domain}";
            };
          }
          {
            qBittorrent = {
              icon = "qbittorrent.svg";
              href = "https://${localMedia.armadarr.domain}/downloads";
              widget = {
                type = "qbittorrent";
                url = "http://localhost:${toString config.services.qbittorrent.webuiPort}";
                username = "";
                password = "";
                fields = [
                  "download"
                  "upload"
                ];
              };
            };
          }
          {
            CoolerControl = {
              icon = "cooler-control.svg";
              href = "https://${localMedia.coolercontrol.domain}";
            };
          }
        ];
      }
    ];

    widgets = [
      {
        resources = {
          label = "System";
          cpu = true;
          memory = true;
        };
      }
      {
        resources = {
          label = "Storage";
          disk = [
            "/"
            constants.paths.mediaDir
          ];
        };
      }
    ];
  };

  systemd.services.homepage-dashboard.serviceConfig = {
    User = "homepage-dashboard";
    Group = "homepage-dashboard";
  };

  systemd.services.homepage-dashboard.environment = {
    HOSTNAME = "127.0.0.1";
    HOMEPAGE_FILE_IMMICH_API_KEY = config.sops.secrets."homepage/immich_api_key".path;
  };

  local.media.dashboard = {
    port = config.services.homepage-dashboard.listenPort;
    auth = true;
  };
}
