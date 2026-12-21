{
  lib,
  fetchurl,
  appimageTools,
  makeWrapper,
  runCommand,
  nix-update,
  writeShellScript,
}: let
  pname = "amethyst-mod-manager";
  version = "2.6.6";

  src = fetchurl {
    url = "https://github.com/ChrisDKN/Amethyst-Mod-Manager/releases/download/v${version}/AmethystModManager-${version}-x86_64.AppImage";
    hash = "sha256-Z/f6IJELULL50SBGKmTkSpMRo/khxSZqGN7lU7PIoDk=";
  };

  # Upstream uses DwarFS, which appimageTools.extract does not support.
  contents = runCommand "${pname}-${version}-extracted" {} ''
    cp ${src} appimage
    chmod +x appimage
    ./appimage --appimage-extract
    cp -a squashfs-root/. $out

    # Desktop protocol handlers launch outside the FHS environment.
    substituteInPlace $out/share/amethyst-mod-manager/Nexus/nxm_handler.py \
      --replace-fail 'os.environ.get("APPIMAGE")' \
        'os.environ.get("AMETHYST_NIX_LAUNCHER") or os.environ.get("APPIMAGE")'
  '';
in
  appimageTools.wrapAppImage {
    inherit pname version;
    src = contents;

    # The bundled Python's sqlite3 module needs a library absent from the AppImage.
    extraPkgs = pkgs: [pkgs.sqlite];

    profile = ''
      # XWayland applies the primary output's DPI to every monitor.
      if [[ -n "''${WAYLAND_DISPLAY:-}" && -z "''${QT_QPA_PLATFORM:-}" ]]; then
        export QT_QPA_PLATFORM='wayland;xcb'
        export _AMM_OWNS_QT_PLATFORM=1
      fi
    '';

    nativeBuildInputs = [makeWrapper];

    extraInstallCommands = ''
      wrapProgram $out/bin/${pname} \
        --set AMETHYST_NIX_LAUNCHER "$out/bin/${pname}"
      install -Dm644 ${contents}/mod-manager.desktop $out/share/applications/amethyst-mod-manager.desktop
      substituteInPlace $out/share/applications/amethyst-mod-manager.desktop \
        --replace-fail 'Exec=mod-manager' "Exec=$out/bin/${pname}"
      install -Dm644 ${contents}/mod-manager.png $out/share/icons/hicolor/256x256/apps/mod-manager.png
    '';

    passthru = {
      inherit src;
      updateScript = writeShellScript "${pname}-update" ''
        exec ${nix-update}/bin/nix-update --flake ${pname}
      '';
    };

    meta = {
      description = "Linux-native mod manager for a variety of games";
      homepage = "https://github.com/ChrisDKN/Amethyst-Mod-Manager";
      license = lib.licenses.gpl3Only;
      platforms = ["x86_64-linux"];
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
      mainProgram = pname;
    };
  }
