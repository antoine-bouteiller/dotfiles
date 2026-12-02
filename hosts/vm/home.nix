{
  config,
  host,
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [../../modules/home];

  # Shared modules use the checkout path normally supplied by NixOS/nix-darwin.
  # apply-remote builds from copied sources without a checkout, so use the flake's store copy.
  local.home-manager.sourcePath = "${inputs.self}";

  local.home-manager = {
    workstation.enable = true;
    # Headless: reached over SSH, no local terminal emulator.
    terminal.enable = false;
    rex = {
      enable = true;
      server.enable = true;
    };
    agents.claude-code.enable = true;
  };

  # The age key exists only while apply-remote activates, which writes it here and
  # removes it after; login runs skip, and secrets stay on disk across reboots.
  sops = {
    age.keyFile = "${config.xdg.stateHome}/sops-nix/age-key.txt";
    defaultSecretsMountPoint = "${config.xdg.stateHome}/sops-nix/secrets.d";
  };
  systemd.user.services.sops-nix.Unit.ConditionPathExists = config.sops.age.keyFile;

  # The VM has no swap. An OOM kill of one command must not stop Rex and every session with it.
  systemd.user.services.rex.Service.OOMPolicy = "continue";
  # Agent commands outrank pi and Rex as OOM victims. Unprivileged processes can only raise it.
  programs.pi-coding-agent.settings.shellCommandPrefix = "echo 1000 > /proc/self/oom_score_adj";

  home = {
    username = host.user;
    homeDirectory = "/home/${host.user}";
    stateVersion = "26.05";
    # Ansible owns the login profile; keep Home Manager from managing it.
    file.".bash_profile".enable = false;
    packages = with pkgs; [
      bat
      yamllint
      agent-browser
      sonarqube-cli
      glab
      alsa-lib # libasound.so.2
      at-spi2-core # libatk-bridge-2.0.so.0
    ];
    sessionVariables = {
      # mise-managed JDKs read this; low enough that several concurrent JVMs fit in RAM.
      JAVA_TOOL_OPTIONS = "-XX:MaxRAMPercentage=25";
      AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.helium;
    };
  };

  # Standalone HM cannot change the login shell; hand interactive bash off to zsh.
  programs.bash = {
    enable = true;
    initExtra = "exec ${lib.getExe pkgs.zsh} -l";
  };

  targets.genericLinux = {
    enable = true;
    # No /dev/dri: Mesa drivers would never load.
    gpu.enable = false;
  };
  # The full archive is 230 MB; shells use C.UTF-8 or en_US.UTF-8.
  i18n.glibcLocales = pkgs.glibcLocalesUtf8;
  programs.home-manager.enable = true;
}
