{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  agents = config.local.home-manager.agents;
  package = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.playwright-cli;
  skill = "${package}/share/skills/playwright-cli";
in {
  config = lib.mkIf (agents.enable && agents.browser == "playwright") {
    home.packages = [package];

    home.file =
      {".agents/skills/playwright-cli".source = skill;}
      // lib.optionalAttrs agents.claude-code.enable {".claude/skills/playwright-cli".source = skill;};

    local.home-manager.agents.extraContext = ''
      ## Browser

      Use `playwright-cli`. It starts a headless Chromium with an empty profile, so it has none of the
      user's logins. Agents in the same project share the default session: pass your own `-s=<name>` to
      every command, and `close` it when done.
    '';
  };
}
