{
  mkModule,
  config,
  lib,
  pkgs,
  inputs,
  ...
} @ args:
mkModule args "local.home-manager.agents" {
  description = "agent CLIs";
  imports = [
    ./browser
    ./claude-code
    ./pi
    ./zaly
    inputs.spec-viewer.homeManagerModules.default
  ];

  # claude-code.enable, pi.enable and zaly.enable are declared by the sub-modules that own them.

  options.secretFile = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "secrets/agent.yaml decrypted by the system; null decrypts it with Home Manager's sops-nix.";
  };

  options.secretFiles = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [];
    description = "Additional decrypted YAML files loaded into pi's and zaly's environment.";
  };

  options.env = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = {};
    description = "Environment variables for every agent CLI.";
  };

  options.extraContext = lib.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Markdown appended to every agent's user instructions.";
  };

  # Shared across every agent CLI: MCP integration and util packages.
  config = {cfg}: {
    sops.secrets.agent = lib.mkIf (cfg.secretFile == null) {
      sopsFile = inputs.self + "/secrets/agent.yaml";
      key = "";
      format = "yaml";
    };

    programs.mcp.enable = lib.mkDefault (config.programs.mcp.servers != {});

    programs.spec-viewer.enable = lib.mkDefault true;
    programs.zsh.shellAliases.sv = "spec-viewer";

    home.packages = with pkgs; [
      # Utils
      rtk
      vtsls
    ];
  };
}
