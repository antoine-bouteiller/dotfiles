{
  lib,
  stdenv,
  bun,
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

      # Plugins from zaly-extensions need Bun APIs. Bun runs from a copy named zaly so process
      # inspectors such as Rex see zaly, not bun; a symlink keeps the target's name on macOS.
      # `bun build --compile` would break runtime plugin imports of @zaly/* and bundled docs.
      # The grep and find tools shell out to rg, and Bun installs pack dependencies.
      mkdir -p $out/libexec/zaly/bin
      cp ${lib.getExe bun} $out/libexec/zaly/zaly
      ln -s ../zaly $out/libexec/zaly/bin/bun
      makeWrapper $out/libexec/zaly/zaly $out/bin/zaly \
        --add-flags $out/lib/zaly/node_modules/@zaly/cli/dist/zaly.mjs \
        --suffix PATH : $out/libexec/zaly/bin:${lib.makeBinPath [ripgrep]}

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
