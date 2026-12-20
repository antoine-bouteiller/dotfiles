{
  mkModule,
  config,
  lib,
  pkgs,
  ...
} @ args:
mkModule args "local.home-manager.desktop" {
  description = "Desktop sessions with GTK/Qt theming and the Noctalia shell";
  imports = [
    ./gtk.nix
    ./qt.nix
    ./noctalia.nix
    ./luciole.nix
  ];
  options.extraNiriBinds = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Host-specific KDL appended inside niri's binds block";
  };
  options.extraNiriConfig = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Host-specific KDL appended to niri's config, e.g. output blocks";
  };

  config = _: {
    local.home-manager.terminal.enable = lib.mkDefault true;
    home.packages = lib.optionals pkgs.stdenv.hostPlatform.isLinux [pkgs.spotify];
    xdg.autostart = let
      spotifyAutostart = pkgs.writeShellApplication {
        name = "spotify-autostart";
        runtimeInputs = [pkgs.systemd pkgs.jq pkgs.coreutils];
        text = ''
          bus() {
            busctl --user --timeout=1s --json=short "$@"
          }

          minimize_to_tray() {
            local item service owner menu action
            item=$(bus get-property org.kde.StatusNotifierWatcher /StatusNotifierWatcher \
              org.kde.StatusNotifierWatcher RegisteredStatusNotifierItems |
              jq -er 'first(.data[] | select(endswith("/org/ayatana/NotificationItem/spotify_client")))') || return 1
            service="''${item%%/*}"
            owner=$(bus call org.freedesktop.DBus /org/freedesktop/DBus \
              org.freedesktop.DBus GetConnectionUnixProcessID s "$service" | jq -er '.data[0]') || return 1
            [[ "$owner" == "$$" ]] || return 1
            menu=$(bus get-property "$service" "/''${item#*/}" org.kde.StatusNotifierItem Menu |
              jq -er '.data') || return 1
            action=$(bus call "$service" "$menu" com.canonical.dbusmenu GetLayout iias 0 1 3 label visible enabled |
              jq -er 'first(.data[1][2][].data | select(.[1].label.data == "Minimize to Tray"
                and .[1].visible.data != false and .[1].enabled.data != false) | .[0])') || return 1
            bus call "$service" "$menu" com.canonical.dbusmenu Event isvu "$action" clicked i 0 0
          }

          # Spotify's --minimized flag works only on Windows.
          (
            for ((attempt = 0; attempt < 30; attempt++)); do
              if ! kill -0 "$$" 2>/dev/null || minimize_to_tray 2>/dev/null; then
                exit 0
              fi
              sleep 1
            done
            echo 'Spotify tray action did not become available' >&2
          ) &
          exec ${lib.getExe pkgs.spotify}
        '';
      };
    in
      lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        enable = true;
        entries = [
          "${pkgs.writeTextDir "spotify.desktop" ''
            [Desktop Entry]
            Type=Application
            Name=Spotify
            Exec=${lib.getExe spotifyAutostart}
          ''}/spotify.desktop"
        ];
      };

    services.udiskie = {
      enable = true;
      tray = "never";
    };

    assertions = [
      {
        assertion = pkgs.stdenv.hostPlatform.isDarwin || config.programs.foot.enable;
        message = "local.home-manager.desktop: the Niri session launches foot; enable local.home-manager.terminal or programs.foot.";
      }
    ];
  };
}
