{
  config,
  lib,
  pkgs,
  ...
}: let
  agents = config.local.home-manager.agents;
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  # Unix socket paths are capped at 104 bytes on macOS, so keep this short.
  agentDataDir = "${config.xdg.dataHome}/ardia-agent";
  # A fixed path, since a store path in a long-lived shell dangles after GC.
  binDir = ".local/libexec/ardia";

  # Under the app's own bundle ID, macOS would send Dock clicks and links to this instance
  # whenever the user's browser is closed. Changing the ID breaks the signature, hence codesign.
  ardia = pkgs.writeShellScript "ardia" ''
    set -euo pipefail
    ardia="$HOME/.local/bin/ardia"
    running() { "$ardia" call status --json </dev/null >/dev/null 2>&1; }

    if [ "''${ARDIA_DATA_DIR:-}" = ${lib.escapeShellArg agentDataDir} ] && ! running; then
      cache=${lib.escapeShellArg "${config.xdg.cacheHome}/ardia-agent"}
      app="$cache/Ardia Agent.app"
      plist="$app/Contents/Info.plist"
      /bin/mkdir -p "$cache"
      exec 9>"$cache/lock"
      ${lib.getExe pkgs.flock} 9
      if ! running; then
        /bin/rm -rf "$app"
        /bin/cp -Rc /Applications/Ardia.app "$app"
        /bin/rm -f "$app/Contents/embedded.provisionprofile"
        /usr/bin/plutil -replace CFBundleIdentifier -string com.ardia.browser.agent "$plist"
        /usr/bin/plutil -replace CFBundleName -string "Ardia Agent" "$plist"
        /usr/bin/plutil -remove CFBundleURLTypes "$plist"
        /usr/bin/plutil -remove CFBundleDocumentTypes "$plist"
        /usr/bin/codesign --force --deep --sign - "$app"
        /usr/bin/open -g -n "$app" --args --background --no-onboarding --data-dir "$ARDIA_DATA_DIR"
        for _ in {1..60}; do
          running && break
          /bin/sleep 0.5
        done
      fi
      exec 9>&-
    fi
    exec "$ardia" "$@"
  '';
in {
  config = lib.mkIf agents.enable (lib.mkMerge [
    (lib.mkIf (agents.browser == "ardia") {
      assertions = [
        {
          assertion = isDarwin;
          message = "local.home-manager.agents.browser = \"ardia\" only supports the macOS app installed by Homebrew.";
        }
      ];

      home.file."${binDir}/ardia".source = ardia;
      # Must run after zsh.nix puts ~/.local/bin, which holds the app's own CLI, first.
      programs.zsh.initContent = lib.mkAfter ''
        path=("$HOME/${binDir}" $path)
      '';

      local.home-manager.agents = {
        env.ARDIA_DATA_DIR = agentDataDir;
        extraContext = ''
          ## Browser

          `ardia` drives a separate background browser with its own cookies and logins, not the user's,
          whatever the ardia skill says. It starts when needed. Only when the user asks for their own
          session, browser or open tabs, run it as `env -u ARDIA_DATA_DIR ardia …`.
        '';
      };

      # The app updates its CLI and rewrites the skill copies it installed, so a store copy would go stale.
      home.activation.ardiaSkill = lib.hm.dag.entryAfter ["writeBoundary" "linkGeneration"] ''
        ardia="$HOME/.local/bin/ardia"
        if [ -x "$ardia" ]; then
          run "$ardia" skills install --target general ${lib.optionalString agents.claude-code.enable "--target claude-code"} --no-cua \
            || warnEcho "Could not install the ardia skill"
        else
          warnEcho "Open Ardia once to install its CLI, then apply again to install its skill"
        fi
      '';
    })
    # Ardia installs its skill by itself, and does not put it back once removed.
    (lib.mkIf (isDarwin && agents.browser != "ardia") {
      home.activation.ardiaSkill = lib.hm.dag.entryAfter ["writeBoundary"] ''
        for skill in "$HOME/.agents/skills/ardia" "$HOME/.claude/skills/ardia"; do
          if [ -f "$skill/.ardia-skill" ]; then run rm -rf "$skill"; fi
        done
      '';
    })
  ]);
}
