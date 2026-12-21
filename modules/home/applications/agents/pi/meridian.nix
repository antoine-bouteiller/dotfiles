{
  config,
  inputs,
  lib,
  mkUserService,
  pkgs,
  ...
} @ args: let
  cfg = config.local.home-manager.agents;
  system = pkgs.stdenv.hostPlatform.system;
  package =
    (inputs.meridian.packages.${system}.default.override {
      claude-code = inputs.self.packages.${system}.claude-code;
    }).overrideAttrs (old: {
      # Upstream outputHash went stale when bun.lock changed (rynfar/meridian@eab8d9b); drop once it matches.
      passthru =
        old.passthru
        // {
          node_modules = old.passthru.node_modules.overrideAttrs {
            outputHash = "sha256-AM2ez86bMsXxn+M3QdQZ+u0mIVMM983SX/bPfboS38I=";
          };
        };
    });
in {
  config = lib.mkIf (cfg.enable && (cfg.pi.enable || cfg.zaly.enable) && cfg.claude-code.enable) (lib.mkMerge [
    {
      home.packages = [package];

      xdg.configFile."meridian/sdk-features.json" = {
        force = true;
        text = builtins.toJSON {
          pi.codeSystemPrompt = false;
          pi.thinking = "adaptive";
        };
      };
    }
    (mkUserService args "meridian" {
      description = "Meridian agent";
      command = lib.getExe package;
      environment = {
        MERIDIAN_MAX_CONCURRENT = "4";
        MERIDIAN_NO_FILE_CHANGES = "1";
        MERIDIAN_TELEMETRY_PERSIST = "1";
        MERIDIAN_TELEMETRY_RETENTION_DAYS = "2";
      };
    })
  ]);
}
