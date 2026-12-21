{
  lib,
  stdenv,
  importNpmLock,
  makeWrapper,
  nodejs,
  ripgrep,
}: let
  inherit ((lib.importJSON ./npm/package.json)) version;
in
  stdenv.mkDerivation {
    pname = "zaly";
    inherit version;

    src = ./npm;

    nativeBuildInputs = [
      importNpmLock.npmConfigHook
      makeWrapper
      nodejs
    ];

    npmDeps = importNpmLock {
      npmRoot = ./npm;
    };

    dontBuild = true;

    installPhase = ''
      runHook preInstall

      mkdir -p $out/lib/zaly
      rm -f node_modules/.package-lock.json
      mv node_modules $out/lib/zaly/node_modules

      # The grep and find tools shell out to rg.
      makeWrapper ${lib.getExe nodejs} $out/bin/zaly \
        --add-flags $out/lib/zaly/node_modules/@zaly/cli/dist/zaly.mjs \
        --suffix PATH : ${lib.makeBinPath [ripgrep]}

      runHook postInstall
    '';

    doInstallCheck = true;

    installCheckPhase = ''
      runHook preInstallCheck
      HOME=$(mktemp -d) $out/bin/zaly --version | grep -q ${version}
      runHook postInstallCheck
    '';

    dontStrip = true;

    passthru.updateScript = ./update.nu;

    meta = {
      description = "Terminal coding agent with instant resume and TypeScript plugins";
      homepage = "https://zaly.dev";
      license = lib.licenses.mit;
      mainProgram = "zaly";
      platforms = lib.platforms.unix;
    };
  }
