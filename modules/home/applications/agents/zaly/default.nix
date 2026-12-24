{
  mkModule,
  config,
  lib,
  pkgs,
  inputs,
  ...
} @ args: let
  agents = config.local.home-manager.agents;
  inherit (config.local.home-manager) sourcePath;
  package = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.zaly;

  secretFile =
    if agents.secretFile != null
    then agents.secretFile
    else config.sops.secrets.agent.path;
  secretFiles = [secretFile] ++ agents.secretFiles;

  models = import ../models.nix {
    inherit lib;
    claudeCode = agents.claude-code.enable;
  };
  # The footer and model picker show these instead of the provider/model id.
  modelNames = {
    "claude-opus-5-6" = "Claude Opus 5.6";
    "claude-sonnet-5-6" = "Claude Sonnet 5.6";
    "gpt-6.3-astra" = "GPT-6.3 Astra";
    "gpt-6.2-sol" = "GPT-6.2 Sol";
    "gpt-6-luna" = "GPT-6 Luna";
  };
  providerModels = provider:
    map (lib.removePrefix "${provider}/") (lib.filter (lib.hasPrefix "${provider}/") models.enabled);

  # replaceModels hides the rest of the bundled catalog from the model picker.
  providers =
    lib.optionalAttrs agents.claude-code.enable {
      anthropic = {
        baseUrl = "http://127.0.0.1:3456/v1";
        apiKey = "x";
        # Meridian has no zaly adapter; pi's is the client-side tool loop zaly needs.
        headers.x-meridian-agent = "pi";
        quirks.sessionHeader = "x-session-affinity";
        replaceModels = true;
        models =
          map (id: {
            inherit id;
            name = modelNames.${id};
            reasoning = true;
            reasoning_options = [
              {
                type = "effort";
                values = ["low" "medium" "high" "xhigh" "max"];
              }
            ];
            input = ["text" "image" "pdf"];
            contextSize = 1000000;
            maxTokens = 128000;
          })
          (providerModels "anthropic");
      };
    }
    // {
      # The secrets export an OpenRouter key, which would otherwise list its whole catalog.
      openrouter = {
        replaceModels = true;
        models = [];
      };
      azure = {
        name = "Azure OpenAI";
        api = "openai-responses";
        quirks = {
          responsesStore = false;
          responsesInclude = ["reasoning.encrypted_content"];
        };
        models =
          map (id: {
            inherit id;
            name = modelNames.${id};
            reasoning = true;
            input = ["text" "image"];
            contextSize = 1050000;
            maxTokens = 128000;
          })
          (providerModels "azure");
      };
    };
  providersFile = pkgs.writeText "zaly-models.json" (builtins.toJSON providers);

  # models.json expands neither baseUrl nor apiKey from the environment, so the Azure
  # credentials are written into it at launch. Every secret file is also exported, as for pi;
  # earlier files take precedence.
  zalyWrapped = pkgs.writeShellScriptBin "zaly" ''
    set -euo pipefail
    umask 077
    ${lib.concatStringsSep "\n" (lib.mapAttrsToList (name: value: "export ${name}=${lib.escapeShellArg value}") agents.env)}
    models=${lib.escapeShellArg "${config.xdg.configHome}/zaly/models.json"}
    mkdir -p "$(dirname "$models")"
    tmp=$(mktemp "$models.XXXXXX")
    ${lib.getExe pkgs.yq-go} -o json . ${lib.escapeShellArg secretFile} \
      | ${lib.getExe pkgs.jq} --slurpfile providers ${providersFile} \
        '$providers[0] * {azure: {baseUrl: "\(.AZURE_OPENAI_BASE_URL)/v1", apiKey: .AZURE_OPENAI_API_KEY}}' >"$tmp"
    mv "$tmp" "$models"
    for f in ${lib.escapeShellArgs (lib.reverseList secretFiles)}; do
      exports=$(${lib.getExe pkgs.yq-go} -o json . "$f" | ${lib.getExe pkgs.jq} -r 'to_entries[] | "export \(.key)=\(.value | @sh)"')
      eval "$exports"
    done
    exec ${lib.getExe package} "$@"
  '';

  palette = import ../../../../../lib/palette.nix {inherit lib;};
  inherit (palette) colors mix;
  # Slots zaly derives from these (headings, menus, diff gutters) keep its defaults.
  theme = {
    id = "dotfiles";
    name = "Dotfiles";
    bg = colors.background;
    fg = colors.text;
    primary = colors.magenta;
    accent = colors.blue;
    muted = colors.textMuted;
    quiet = {
      fg = colors.textDim;
      italic = true;
    };
    comment = {
      fg = colors.textFaint;
      italic = true;
    };
    delim = colors.textSubtle;
    ui = {
      bg = colors.backgroundDim;
      fg = colors.text;
    };
    highlight = {
      bg = colors.surface;
      fg = colors.text;
    };
    selection.bg = colors.surfaceRaised;
    divider = colors.surfaceHover;
    border = colors.surfaceHover;
    borderTitle = {
      bold = true;
      fg = colors.periwinkle;
    };
    code.bg = colors.backgroundDim;
    success = colors.green;
    info = colors.cyan;
    warn = colors.yellow;
    error = colors.red;
    syntaxBoolean = colors.orange;
    syntaxConstant = colors.pink;
    syntaxField = colors.rose;
    syntaxFunction = colors.blue;
    syntaxNumber = colors.orange;
    syntaxSpecial = colors.cyan;
    syntaxString = colors.green;
    mdCode = {
      bg = colors.surface;
      fg = colors.orange;
    };
    mdListBullet = colors.magenta;
    diffAdd.bg = mix colors.background colors.green 0.8;
    diffDel.bg = mix colors.background colors.red 0.8;
  };

  # zaly rejects unknown server keys, so agent-specific extras such as pi's exposure are dropped.
  mcpServers = lib.optionalAttrs config.programs.mcp.enable (lib.mapAttrs (_: server:
      if server.url or null != null
      then {
        type = "http";
        inherit (server) url;
        headers = server.headers or {};
      }
      else {
        type = "stdio";
        inherit (server) command;
        args = server.args or [];
        env = server.env or {};
      })
    config.programs.mcp.servers);

  settings = {
    ui = {
      theme = theme.id;
      # Footer widgets from the zaly-extensions status_panel plugin; `*` keeps other plugins' widgets.
      footer = {
        left = ["spinner status" "scroll" "ctx_bar" "*"];
        right = ["task_timer" "turn_metrics" "model_info"];
      };
    };
    model = models.default;
    reasoning = "high";
    compaction.backgroundThreshold = 0.6;
    # Under the Kitty keyboard protocol, Option arrives as alt and Cmd as meta. Each entry
    # replaces the action's default keys (ctrl-w and ctrl-y).
    keymap = {
      "input.deleteWordBack" = "alt-backspace";
      "app.copy" = "meta-c";
    };
    # Default tools minus web search, which has no provider key configured.
    tools = ["-search"];
    packs = [
      "https://github.com/antoine-bouteiller/zaly-extensions"
      "https://github.com/antoine-bouteiller/skills"
    ];
    mcp = mcpServers;
    permissions = {
      # Allow every network destination for fetch and sandboxed Bash without prompting.
      network.allow = ["*"];
      # Run every MCP action (namespace.functionName) without prompting.
      mcp.tools.allow = ["*"];
      # Reads are already allowed everywhere; grant writes to the workspace, ~/.local and this
      # checkout. A store copy (standalone vm) is read-only, so it is left out.
      write.allow =
        ["~/Workspace" "~/.local"]
        ++ lib.optional (!lib.hasPrefix builtins.storeDir sourcePath) sourcePath;
    };
  };
  settingsFile = pkgs.writeText "zaly-config.json" (builtins.toJSON settings);
in
  mkModule args "local.home-manager.agents.zaly" {
    description = "zaly coding agent";

    config = _:
      lib.mkIf agents.enable {
        home.packages = [zalyWrapped];

        xdg.configFile."zaly/themes/${theme.id}.json".text = builtins.toJSON theme;
        # User instructions, loaded in every session.
        xdg.configFile."zaly/AGENTS.md".text = builtins.readFile ./AGENTS.md + lib.optionalString (agents.extraContext != "") "\n${agents.extraContext}";

        # zaly saves project trust decisions in config.json, so it must stay writable.
        # mcp is replaced, not merged, so servers removed from Nix disappear.
        home.activation.zalyConfig = lib.hm.dag.entryAfter ["writeBoundary"] ''
          file=${lib.escapeShellArg "${config.xdg.configHome}/zaly/config.json"}
          mkdir -p "$(dirname "$file")"
          [ -s "$file" ] || echo '{}' > "$file"
          merged=$(${lib.getExe pkgs.jq} -s '.[0] * .[1] + {mcp: .[1].mcp}' "$file" ${settingsFile})
          printf '%s\n' "$merged" > "$file"
        '';
      };
  }
