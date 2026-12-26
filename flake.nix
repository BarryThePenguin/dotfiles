{
  description = "Jonno's machine configuration: nix-darwin and home-manager";

  inputs = {
    # Pinned explicitly: do not rely on the per-machine nixpkgs registry
    # (Determinate's weekly FlakeHub snapshot). Renovate updates flake.lock.
    nixpkgs.url = "github:NixOS/nixpkgs/c6886d43ba48ee635b6fdd0959ce725b4d72efd2";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/01dde221faa09bec1d8a34520c7dfba645eacb13";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/b6cc56a63aff4bbf35f9b147820d3ff55a4acdce";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Determinate Nix owns the daemon. Its nix-darwin module lets us keep
    # nix.enable = false while still declaring Nix settings and GC strategy.
    determinate = {
      url = "github:DeterminateSystems/determinate/0708f5aebb7de7751ac1b4af184a103d086bf3d0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nix-darwin,
      home-manager,
      determinate,
      ...
    }:
    let
      systems = [
        "aarch64-darwin"
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              config.allowUnfree = true;
            }
          )
        );

      mkDarwin =
        profile:
        nix-darwin.lib.darwinSystem {
          system = "aarch64-darwin";
          specialArgs = { inherit profile; };
          modules = [
            determinate.darwinModules.default
            ./nix/darwin.nix
            home-manager.darwinModules.home-manager
            {
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.backupFileExtension = "hm-backup";
              home-manager.users.jonno = import ./nix/home.nix { inherit profile; };
            }
          ];
        };
    in
    {
      darwinConfigurations.home = mkDarwin "home";
      darwinConfigurations.work = mkDarwin "work";

      # The devcontainer is Linux, so nix-darwin does not apply. Keep an
      # explicit home-manager configuration for the vscode user that shares the
      # same dotfiles and base tool set.
      homeConfigurations.devcontainer = home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          system = "x86_64-linux";
          config.allowUnfree = true;
        };
        modules = [
          (import ./nix/home.nix { profile = "devcontainer"; })
          {
            home.username = "vscode";
            home.homeDirectory = "/home/vscode";
          }
        ];
      };

      devShells = forAllSystems (
        pkgs:
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              bash
              coreutils
              git
              hk
              jq
              nodejs_26
              prettier
              shellcheck
            ];
          };
        }
      );

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
