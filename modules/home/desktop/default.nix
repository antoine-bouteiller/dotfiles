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
    xdg.autostart = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      enable = true;
      entries = [
        "${pkgs.writeTextDir "spotify.desktop" ''
          [Desktop Entry]
          Type=Application
          Name=Spotify
          Exec=${lib.getExe pkgs.spotify} --minimized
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
