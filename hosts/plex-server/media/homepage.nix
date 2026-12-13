{
  config,
  lib,
  pkgs,
  ...
}: let
  localMedia = config.local.media;

  groups = [
    [
      {
        name = "Trash Guides";
        icon = "trash-guides.png";
        href = "https://trash-guides.info";
      }
      {
        name = "Cloudflare";
        icon = "cloudflare.svg";
        href = "https://dash.cloudflare.com";
      }
    ]
    [
      {
        name = "Armadarr";
        icon = "armadarr.svg";
        href = "https://${localMedia.armadarr.domain}";
      }
      {
        name = "Plex";
        icon = "plex.svg";
        href = "https://app.plex.tv";
      }
      {
        name = "Immich";
        icon = "immich.svg";
        href = "https://${localMedia.immich.domain}";
      }
    ]
    [
      {
        name = "AdGuard";
        icon = "adguard-home.svg";
        href = "https://${localMedia.adguard.domain}";
      }
      {
        name = "qBittorrent";
        icon = "qbittorrent.svg";
        href = "https://${localMedia.qbittorrent.domain}";
      }
      {
        name = "CoolerControl";
        icon = "cooler-control.svg";
        href = "https://${localMedia.coolercontrol.domain}";
      }
    ]
  ];

  renderLink = link: ''<a href="${link.href}"><img src="icons/${link.icon}" alt=""><span>${link.name}</span></a>'';
  renderGroup = links: ''<nav>${lib.concatMapStrings renderLink links}</nav>'';

  index = pkgs.writeText "index.html" ''
    <!doctype html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Antoine's Dashboard</title>
    <style>
      :root { color-scheme: dark; }
      body { margin: 0; min-height: 100vh; display: grid; place-content: center; gap: 1.5rem; padding: 2rem; box-sizing: border-box; background: #111827; color: #e5e7eb; font: 15px/1.4 system-ui, sans-serif; }
      nav { display: grid; grid-template-columns: repeat(auto-fill, minmax(12rem, 1fr)); gap: 0.75rem; width: min(48rem, 90vw); }
      a { display: flex; align-items: center; gap: 0.75rem; padding: 0.75rem 1rem; border-radius: 0.5rem; background: #1f2937; color: inherit; text-decoration: none; }
      a:hover { background: #374151; }
      img { width: 2rem; height: 2rem; object-fit: contain; }
    </style>
    </head>
    <body>
    ${lib.concatMapStringsSep "\n" renderGroup groups}
    </body>
    </html>
  '';
in {
  local.media.dashboard = {
    root = pkgs.runCommand "dashboard" {} ''
      mkdir -p $out
      cp ${index} $out/index.html
      cp -r ${./icons} $out/icons
    '';
    auth = true;
  };
}
