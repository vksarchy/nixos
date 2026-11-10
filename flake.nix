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
    howcopy = {
      url = "path:./vendor/howcopy";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    herdr = {
      url = "github:ogulcancelik/herdr";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    llm-agents = {
      url = "github:numtide/llm-agents.nix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      # Without this nixvim locks a second, independent nixpkgs: a whole extra
      # tree to fetch and evaluate, and a second set of store paths for
      # anything the plugins pull in.  Both are nixos-unstable anyway.
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    hermes-agent = {
      # Pinned to the 2026-10-09 revision. Its nix/pm-packages.nix patches
      # patchelf for a bug that only exists in patchelf 0.19.2, and nixpkgs
      # reverted to 0.15.2 on 2026-10-30, so on current nixos-unstable the
      # patch no longer applies and the build dies in patchPhase. Drop the
      # pin once upstream guards that override by patchelf version.
      url = "github:NousResearch/hermes-agent/5f045f842a60184748dda30acb9fecbd961cc18b";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      # Its own home-manager pin was months behind ours and is only dead weight
      # here -- we never use its HM modules.
      inputs.home-manager.follows = "home-manager";
    };

    nixard = {
      url = "github:manelinux/nixard";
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
        ./home/steam.nix
        ./home/image-viewer.nix
        ./home/herdr.nix
        ./home/zellij.nix
        ./home/vscodium.nix
        ./home/zed.nix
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
            home-manager.nixosModules.home-manager
            flatpaks.nixosModules.default
            agenix.nixosModules.default
            stylix.nixosModules.stylix
            inputs.hermes-agent.nixosModules.default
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
      # prometheus (laptop, daily driver), karuppu (desktop, gaming box --
      # reclaimed from the Windows install it had been repurposed to) and
      # potato (light laptop on the old mactheus hardware). Adding a machine
      # stays a three-line entry here plus a directory under ./devices.
      nixosConfigurations = {
        prometheus = mkWorkstation {
          deviceModule = ./devices/laptop/prometheus/default.nix;
        };

        # Took over from prometheus while that laptop is out of reach; has no
        # access to secrets/ yet (see its device file).
        tomato = mkWorkstation {
          deviceModule = ./devices/laptop/tomato/default.nix;
        };

        karuppu = mkWorkstation {
          deviceModule = ./devices/desktop/karuppu/default.nix;
        };

        # Light machine on the old mactheus hardware, reinstalled under a
        # new name. workstation.profile.full = false in the device module
        # drops the desktop-class NixOS modules; hmImports below drops most
        # of the desktop-class home-manager ones too (steam, kitty,
        # wireplumber, ...) that baseHmImports would otherwise pull in
        # regardless of those NixOS toggles. niri/noctalia is kept.
        potato = mkWorkstation {
          deviceModule = ./devices/laptop/potato/default.nix;
          hmImports = [
            ./home/minimal.nix
            ./home/ssh.nix
            ./home/zsh.nix
            ./home/niri.nix
            ./home/image-viewer.nix
            ./home/herdr.nix
            ./home/zellij.nix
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
