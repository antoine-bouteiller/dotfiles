{lib, ...}: {
  imports = [
    ./ardia.nix
    ./playwright.nix
  ];

  options.local.home-manager.agents.browser = lib.mkOption {
    type = lib.types.nullOr (lib.types.enum ["ardia" "playwright"]);
    default = null;
    description = "Browser CLI given to the agents, with its skill. Both start a separate browser on demand.";
  };
}
