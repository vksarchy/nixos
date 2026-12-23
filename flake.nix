{
  description = "Sid's trying to be advanced nix flake";

  inputs = {
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    noctalia = {
      url = "github:noctalia-dev/noctalia";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Backing CLI for the noctalia ai-usagebar plugin, which shells out to
    # `ai-usagebar usage --json` and declares the binary as a dependency.
    ai-usagebar = {
      url = "github:akitaonrails/ai-usagebar";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Vendored: howcopy lives in a private repo, so a github:/git+file: input
    # would break CI and fresh installs (no access to this local checkout).
    # Keep this copy in sync with ~/Documents/Dev-Projects/howcopy.
    #   howcopy = {
    #     url = "path:./vendor/howcopy";
    #     inputs.nixpkgs.follows = "nixpkgs-unstable";
    #    };

    herdr = {
      url = "github:ogulcancelik/herdr";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Tracks upstream Claude Code releases directly, so it can be bumped alone:
    #   nix flake update claude-code
    claude-code = {
      url = "github:sadjow/claude-code-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Tanpura drone for the terminal, run as `tanpura-droid`.  Bump with:
    #   nix flake update tanpura
    tanpura = {
      url = "github:vksarchy/tanpura-nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    luciole = {
      url = "github:noctalia-dev/luciole";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      # Without this nixvim locks a second, independent nixpkgs: a whole extra
      # tree to fetch and evaluate, and a second set of store paths for
      # anything the plugins pull in.  Both are nixos-unstable anyway.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # nixard = {
    #   url = "github:manelinux/nixard";
    #   inputs.nixpkgs.follows = "nixpkgs-unstable";
    # };

    pi = {
      url = "github:earendil-works/pi";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    torlink = {
      url = "github:baairon/torlink";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    stylix = {
      url = "github:danth/stylix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    flatpaks.url = "github:in-a-dil-emma/declarative-flatpak/latest";
  };

  outputs =
    {
      nixpkgs-unstable,
      home-manager,
      agenix,
      flatpaks,
      stylix,
      disko,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      lib = nixpkgs-unstable.lib;

      # Home Manager modules shared across all workstations
      baseHmImports = [
        ./home/common.nix
        ./home/ssh.nix
        ./home/zsh.nix
        ./home/niri.nix
        ./home/qtile.nix
        ./home/image-viewer.nix
        ./home/herdr.nix
        #       ./home/zellij.nix
        ./home/vscodium.nix
        ./modules/emacs/hm.nix
      ];

      mkWorkstation =
        {
          deviceModule,
          hmImports ? baseHmImports, # Override the whole HM import set (e.g. for a non-desktop host)
          extraHmImports ? [ ], # Machine/role specific HM modules, added on top of hmImports
          extraModules ? [ ], # Extra NixOS system modules
        }:
        lib.nixosSystem {
          # No `system` argument: every device's hardware-configuration.nix
          # sets nixpkgs.hostPlatform, which is the current way to pin the
          # platform. Passing both means two places to disagree.
          specialArgs = { inherit inputs; };
          modules = [
            deviceModule
            # Package overlays (pinned pkg overrides). See overlays/README.md.
            { nixpkgs.overlays = import ./overlays; }
            home-manager.nixosModules.home-manager
            flatpaks.nixosModules.default
            agenix.nixosModules.default
            disko.nixosModules.disko
            stylix.nixosModules.stylix
            {
              home-manager = {
                useGlobalPkgs = true;
                useUserPackages = true;
                backupFileExtension = "backup";
                extraSpecialArgs = { inherit inputs; };

                sharedModules = [
                  (
                    { osConfig, ... }:
                    {
                      _module.args.hostName = osConfig.networking.hostName;
                    }
                  )
                ];

                users.sid = {
                  imports = hmImports ++ extraHmImports;
                };
              };
            }
          ]
          ++ extraModules;
        };
    in
    {
      # tomato (laptop, daily driver), karuppu (desktop, gaming box --
      # reclaimed from the Windows install it had been repurposed to) and
      # potato (old MacBook Pro, minimal oxwm setup).
      # Adding a machine stays a three-line entry here plus a directory
      # under ./devices.
      nixosConfigurations = {
        # Has no access to the older secrets/ files (see its device file and
        # secrets/secrets.nix); it has its own instead.
        tomato = mkWorkstation {
          deviceModule = ./devices/laptop/tomato/default.nix;
        };

        karuppu = mkWorkstation {
          deviceModule = ./devices/desktop/karuppu/default.nix;
        };

        # Does not use the shared HM set: see home/potato.nix.
        potato = mkWorkstation {
          deviceModule = ./devices/laptop/potato/default.nix;
          hmImports = [
            ./home/potato.nix
            ./home/ssh.nix
          ];
        };

        # Throwaway: practice target for the disko install flow in a VM.
        disko-test = lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            disko.nixosModules.disko
            ./devices/test/disko-vm/default.nix
          ];
        };
      };

      # `nix fmt` and the `nixfmt --check` step in CI both resolve to this, so
      # the formatter the repo is checked against can never drift from the one
      # it is formatted with.
      #
      # `nixfmt`, not `nixfmt-rfc-style`: as of this nixpkgs the two are the
      # same derivation (nixfmt-1.5.0) and the -rfc-style name is an alias that
      # warns "nixfmt-rfc-style is now the same as pkgs.nixfmt which should be
      # used instead" on every evaluation, including in CI.
      formatter.${system} = nixpkgs-unstable.legacyPackages.${system}.nixfmt;
    };
}
