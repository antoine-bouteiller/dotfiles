{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  nodejs,
  playwright-driver,
}: let
  source = lib.importJSON ./sources.json;
  tarballs = lib.mapAttrs (_: fetchurl) source.packages;
  browser = playwright-driver.components.chromium-headless-shell;
in
  stdenvNoCC.mkDerivation {
    pname = "playwright-cli";
    inherit (source) version;

    dontUnpack = true;

    nativeBuildInputs = [makeWrapper];

    installPhase = ''
      runHook preInstall

      modules=$out/lib/node_modules
      ${lib.concatStrings (lib.mapAttrsToList (name: tarball: ''
          mkdir -p $modules/${name}
          tar xzf ${tarball} --strip-components=1 -C $modules/${name}
        '')
        tarballs)}
      mkdir -p $out/share
      ln -s $modules/@playwright/cli/skills $out/share/skills

      browser=$(echo ${browser}/chrome-headless-shell-*/chrome-headless-shell)
      test -x "$browser"
      makeWrapper ${lib.getExe nodejs} $out/bin/playwright-cli \
        --add-flags $modules/@playwright/cli/playwright-cli.js \
        --set-default PLAYWRIGHT_MCP_EXECUTABLE_PATH "$browser" \
        --set NO_UPDATE_NOTIFIER 1

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      $out/bin/playwright-cli --version | grep -qF ${source.version}
      test -f $out/share/skills/playwright-cli/SKILL.md
      runHook postInstallCheck
    '';

    passthru.updateScript = ./update.nu;

    meta = {
      description = "Playwright command line for coding agents, with a headless Chromium";
      homepage = "https://github.com/microsoft/playwright-cli";
      license = lib.licenses.asl20;
      mainProgram = "playwright-cli";
      platforms = ["x86_64-linux" "aarch64-linux" "aarch64-darwin"];
    };
  }
