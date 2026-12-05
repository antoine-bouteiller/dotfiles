{
  description = "Starter Configuration for MacOS and NixOS";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    darwin = {
      url = "github:LnL7/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Preserve upstream nixpkgs pins so the Noctalia cache's store paths match.
    noctalia-greeter.url = "github:noctalia-dev/noctalia-greeter/cachix";
    luciole.url = "github:noctalia-dev/luciole/cachix";
    umbriel.url = "github:noctalia-dev/umbriel/cachix";
    autoscan = {
      url = "github:antoine-bouteiller/autoscan";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    armadarr = {
      url = "github:antoine-bouteiller/armadarr";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    spec-viewer = {
      url = "github:antoine-bouteiller/spec-viewer/main";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    meridian = {
      url = "github:rynfar/meridian/meridian-v1.97.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Linux CLI and server; the lock records the immutable release URL behind this channel.
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/preview.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixos-hardware.url = "github:NixOS/nixos-hardware/master";
    # External Claude Code skills, pinned as non-flake sources.
    agent-browser-skill = {
      url = "github:vercel-labs/agent-browser";
      flake = false;
    };
    # Public fixture; local apply overrides it with the .private flake.
    privateConfig = {
      url = "path:./private-config";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    ...
  } @ inputs: let
    globals = import ./globals.nix {inherit inputs;};
    libHelpers = import ./lib {inherit inputs globals self;};
    inherit (libHelpers) mkDarwinHost mkNixosHost;

    linuxSystems = ["x86_64-linux"];
    darwinSystems = ["aarch64-darwin"];
    allSystems = linuxSystems ++ darwinSystems;
    forAllSystems = f: nixpkgs.lib.genAttrs allSystems f;

    mkApp = scriptName: system: mkAppWith scriptName system [];
    mkAppWith = scriptName: system: runtimeInputs: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      type = "app";
      program = "${(pkgs.writeScriptBin scriptName ''
        #!${pkgs.nushell}/bin/nu --no-config-file
        def main --wrapped [...args: string] {
          print "Running ${scriptName} for ${system}"
          ${nixpkgs.lib.optionalString (runtimeInputs != []) "$env.PATH = ($env.PATH | prepend ${builtins.toJSON (map (p: "${p}/bin") runtimeInputs)})"}
          exec ${pkgs.nushell}/bin/nu --no-config-file ${self}/apps/${system}/${scriptName} ...$args
        }
      '')}/bin/${scriptName}";
    };
    keyTools = system: with nixpkgs.legacyPackages.${system}; [age sops bitwarden-cli];
    mkApps = system:
      {
        "rekey" = mkAppWith "rekey" system (keyTools system);
        "apply" = mkAppWith "apply" system (nixpkgs.lib.optional (builtins.elem system linuxSystems) self.packages.${system}.sudo-dialog);
        "clean" = mkApp "clean" system;
        "update" = mkApp "update" system;
        "update-input" = mkApp "update-input" system;
      }
      // nixpkgs.lib.optionalAttrs (builtins.elem system darwinSystems) {
        "apply-remote" = mkApp "apply-remote" system;
        "apply-all" = mkApp "apply-all" system;
      }
      // nixpkgs.lib.optionalAttrs (builtins.elem system linuxSystems) {
        "bootstrap" = mkAppWith "bootstrap" system (keyTools system);
        "noctalia-diff" = mkApp "noctalia-diff" system;
        "pin" = mkApp "pin" system;
        "secure-boot" = mkApp "secure-boot" system;
      };
  in {
    apps = nixpkgs.lib.genAttrs allSystems mkApps;

    packages = forAllSystems (
      system: let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
      in
        {
          bun = pkgs.callPackage ./pkgs/bun {};
          vite-plus = pkgs.callPackage ./pkgs/vite-plus {};
          claude-code = pkgs.callPackage ./pkgs/claude-code {};
          caddy-with-plugins = pkgs.callPackage ./pkgs/caddy-with-plugins {};
          fff-mcp = pkgs.callPackage ./pkgs/fff-mcp {};
          pi = pkgs.callPackage ./pkgs/pi {};
          ai-usagebar = pkgs.callPackage ./pkgs/ai-usagebar {};
          rex = pkgs.callPackage ./pkgs/rex {};
          sudo-dialog = pkgs.callPackage ./pkgs/sudo-dialog.nix {};
        }
        // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          helium = pkgs.callPackage ./pkgs/helium.nix {};
          amethyst-mod-manager = pkgs.callPackage ./pkgs/amethyst-mod-manager.nix {};

          install-iso = self.nixosConfigurations.iso.config.system.build.isoImage;
        }
        // nixpkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          neostation = pkgs.callPackage ./pkgs/neostation {};
        }
    );

    checks = forAllSystems (
      system: let
        darwinChecks = nixpkgs.lib.optionalAttrs (builtins.elem system darwinSystems) (
          # ponytail: CI omits the builder VM; restore coverage when CI has a Linux builder.
          nixpkgs.lib.mapAttrs (_: cfg:
            (cfg.extendModules {
              modules = [{nix.linux-builder.enable = nixpkgs.lib.mkForce false;}];
            }).system)
          self.darwinConfigurations
        );
        # `iso` is deliberately excluded: CI would build a full ISO on every push.
        # Include desktop once its on-device hardware configuration is tracked.
        nixosChecks = nixpkgs.lib.optionalAttrs (builtins.elem system linuxSystems) (
          nixpkgs.lib.mapAttrs (_: cfg: cfg.config.system.build.toplevel)
          (builtins.removeAttrs self.nixosConfigurations (
            ["iso"] ++ nixpkgs.lib.optional (!builtins.pathExists ./hosts/desktop/hardware-configuration.nix) "desktop"
          ))
        );
      in
        darwinChecks
        // nixosChecks
        // nixpkgs.lib.optionalAttrs (system == "x86_64-linux") {
          vm = self.homeConfigurations.vm.activationPackage;
        }
    );

    darwinConfigurations."lv6cfqjl6l-macos" = mkDarwinHost {
      name = "macbook";
      hostname = "lv6cfqjl6l-macos";
      system = "aarch64-darwin";
    };

    homeConfigurations.vm = inputs.home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        system = "x86_64-linux";
        config.allowUnfree = true;
      };
      extraSpecialArgs = {
        inherit inputs globals;
        host = globals.hosts.vm // {name = "vm";};
        mkModule = import ./lib/module.nix nixpkgs.lib;
        mkUserService = import ./lib/user-service.nix nixpkgs.lib;
      };
      modules = [./hosts/vm/home.nix];
    };

    nixosConfigurations = {
      iso = mkNixosHost {
        hostname = "iso";
        system = "x86_64-linux";
      };

      plex-server = mkNixosHost {
        hostname = "plex-server";
        system = "x86_64-linux";
        extraModules = [
          inputs.autoscan.nixosModules.default
          inputs.armadarr.nixosModules.default
        ];
      };

      desktop = mkNixosHost {
        hostname = "desktop";
        system = "x86_64-linux";
      };

      "antoine-dell" = mkNixosHost {
        name = "dell";
        hostname = "antoine-dell";
        system = "x86_64-linux";
        extraModules = [inputs.nixos-hardware.nixosModules.dell-xps-15-9500-nvidia];
      };
    };
  };
}
