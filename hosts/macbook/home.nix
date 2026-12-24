{
  pkgs,
  config,
  ...
}: let
  inherit (config.home) homeDirectory;
in {
  local.home-manager.workstation.enable = true;
  local.home-manager.agents.claude-code.enable = true;
  local.home-manager.agents.zaly.enable = true;
  local.home-manager.agents.browser = "ardia";
  local.home-manager.ai-usagebar.enable = true;

  home = {
    packages = [
      pkgs.dockutil
    ];
    stateVersion = "25.11";
  };

  home.sessionPath = [
    "${homeDirectory}/.npm-packages/bin"
    "${homeDirectory}/Library/Android/sdk/platform-tools"
  ];
  home.sessionVariables = {
    NODE_PATH = "${homeDirectory}/.npm-packages/lib/node_modules";
    # Android Studio's default SDK root; the brew cask's sdkmanager would otherwise use its own prefix.
    ANDROID_HOME = "${homeDirectory}/Library/Android/sdk";
  };

  home.file.".npmrc".text = ''
    @work:registry=http://nexus.example.com/repository/npm/
    prefix=${homeDirectory}/.npm-packages
  '';

  manual.manpages.enable = false;

  # zsh exports XDG_CONFIG_HOME, so Home Manager must write configs there instead of
  # ~/Library/Application Support.
  xdg.enable = true;
}
