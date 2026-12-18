{
  nixConfig = {
    extra-substituters = [
      "https://zed-industries.cachix.org"
    ];
    extra-trusted-public-keys = [
      "zed-industries.cachix.org-1:fgVpvtdF+ssrgP1lB6EusuR3uM6bNcncWduKxri3u6Y="
    ];
  };
  inputs = {
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";

    nixpkgs-stable.url = "github:NixOS/nixpkgs/nixos-24.11";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    # 週次でビルドされる nix-index DB。flakes では programs.command-not-found の
    # dbPath がチャンネル内を指して存在しないため、こちらで置き換える。
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # llama.cpp 0.7.0+ only (tolerates unanchored JSON Schema patterns used by
    # AI clients). Keeps the main nixpkgs pin untouched.
    nixpkgs-llama.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    rust-overlay.url = "github:oxalica/rust-overlay";

    android-nixpkgs = {
      url = "github:tadfisher/android-nixpkgs";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hyprsome.url = "github:sopa0/hyprsome";

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-doom-emacs-unstraightened = {
      url = "github:marienz/nix-doom-emacs-unstraightened";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    pre-commit-hooks = {
      url = "github:cachix/pre-commit-hooks.nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Dux Modular Shell (DMS). nixpkgs は follows しない:
    # このリポジトリの nixpkgs は quickshell 0.3.0 で DMS 2.x には古いため、
    # DMS 側の pin (quickshell 0.3.2) でビルドしたものを使う。
    dms.url = "github:AvengeMedia/DankMaterialShell/v2.1.2";

    # Dux Calendar (dcal) — DMS の Todo Planner / カレンダーカードの同期バックエンド。
    # homeModules.dank-calendar がビルド用 pkgs を引数で受け取るため、nixpkgs の
    # follows は不要 (ホスト側の pkgs で dcal + dux-qt-base をビルドする)。
    dcal.url = "github:duxlabs-dev/dux-calendar";
    late-sh = {
      url = "github:mpiorowski/late-sh";
      inputs.rust-overlay.follows = "rust-overlay";
    };
  };

  outputs =
    inputs@{
      self,
      flake-parts,
      home-manager,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.pre-commit-hooks.flakeModule
      ];
      systems = [
        "x86_64-linux"
      ];
      perSystem =
        {
          config,
          lib,
          pkgs,
          system,
          ...
        }:
        let
          # `nix run .#emacs` / `nix run .#nvim` 用のエディタ環境。ホストの
          # home-manager 設定から独立した最小構成で評価するので、どのマシンでも
          # 同じものを起動できる。重いパッケージ群はホスト側と同じ
          # nixpkgs/設定ファイルから作られるため、通常はビルド済みの store path
          # がそのまま使われる。
          mkStandaloneHome =
            modules:
            (inputs.home-manager.lib.homeManagerConfiguration {
              pkgs = import inputs.nixpkgs {
                inherit system;
                config.allowUnfree = true;
              };
              modules = [ ./configs/home-manager/standalone.nix ] ++ modules;
            }).config;

          # Doom Emacs
          doom-emacs =
            (mkStandaloneHome [
              inputs.nix-doom-emacs-unstraightened.homeModule
              ./configs/home-manager/emacs
            ]).programs.doom-emacs;

          # DOOMLOCALDIR は home-manager が評価時に絶対パスで埋め込むため、
          # 別ユーザーのマシンでも動くように $HOME 基準へ差し替える。
          emacs = pkgs.symlinkJoin {
            name = "emacs-doom";
            paths = [ doom-emacs.finalEmacsPackage ];
            nativeBuildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/emacs \
                --run 'export DOOMLOCALDIR="''${DOOMLOCALDIR:-$HOME/.local/share/nix-doom}"'
            '';
          };

          # Nixvim
          nvim =
            (mkStandaloneHome [
              inputs.nixvim.homeModules.nixvim
              ./configs/home-manager/neovim
            ]).programs.nixvim.build.package;
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks = {
              nixfmt.enable = true;
              deadnix.enable = true;
              statix.enable = true;
              check-merge-conflicts.enable = true;
              detect-private-keys.enable = true;
              check-added-large-files.enable = true;
              end-of-file-fixer.enable = true;
              check-toml.enable = true;
              shellcheck = {
                enable = true;
                files = "(^configs/home-manager/x/\\.xprofile$|^configs/home-manager/x/\\.xinitrc$)";
                types = [ "text" ];
                args = [
                  "-s"
                  "bash"
                  "-e"
                  "SC1090"
                ];
              };
              eval-flake = {
                enable = true;
                name = "nix flake check (evaluate only)";
                entry = "nix flake check --no-build --keep-going";
                pass_filenames = false;
                always_run = true;
                stages = [ "pre-push" ];
              };
            };
          };

          # Evaluate every host/home config without building anything, so
          # `nix flake check` fails fast on module-tree breakage (typos, missing
          # files, option errors) that would otherwise only surface at rebuild.
          #
          # NOTE: drv のパスをビルドスクリプトに埋めると、`--no-build` 時に
          # 未 instantiate の drv を入力として要求して落ちる。評価の強制は
          # deepSeq で行い、derivation 自体は空にする。
          checks.eval-all =
            let
              drvs =
                lib.mapAttrsToList (_: cfg: cfg.config.system.build.toplevel.drvPath) self.nixosConfigurations
                ++ lib.mapAttrsToList (_: cfg: cfg.activationPackage.drvPath) self.homeConfigurations;
            in
            builtins.deepSeq drvs (pkgs.runCommandLocal "eval-all" { } "touch $out");

          devShells.default = pkgs.mkShell {
            name = "nix-dotfiles";
            nativeBuildInputs = with pkgs; [
              nixfmt
              nil
              git
              deadnix
              statix
            ];
            shellHook = ''
              ${config.pre-commit.installationScript}
            '';
          };

          formatter = pkgs.nixfmt;

          packages = {
            inherit emacs nvim;
            doom = doom-emacs.finalDoomPackage;
          };

          apps = {
            emacs = {
              type = "app";
              program = "${emacs}/bin/emacs";
            };
            nvim = {
              type = "app";
              program = "${nvim}/bin/nvim";
            };
            doom = {
              type = "app";
              program = "${doom-emacs.finalDoomPackage}/bin/doom";
            };
            rebuild = {
              type = "app";
              program = "${pkgs.writeShellScript "rebuild-nixos" ''
                exec sudo nixos-rebuild switch --flake .
              ''}";
            };
          };
        };
      flake = {
        overlays = {
          default = import inputs.rust-overlay;
          # rust-overlay = import inputs.rust-overlay;
        };
        lib = import ./lib inputs;

        nixosConfigurations = {
          kilimanjaro = inputs.nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            modules = [
              ./systems/nixos/kilimanjaro
            ];
          };
          manaslu = inputs.nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            modules = [
              ./systems/nixos/manaslu
              inputs.sops-nix.nixosModules.sops
              home-manager.nixosModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.extraSpecialArgs = {
                  inherit inputs;
                };
                home-manager.sharedModules = [
                  inputs.nixvim.homeModules.nixvim
                  inputs.nix-doom-emacs-unstraightened.homeModule
                  inputs.dms.homeModules.dank-material-shell
                  inputs.dcal.homeModules.dank-calendar
                  inputs.nix-index-database.homeModules.default
                  # niri 連携モジュール (homeModules.niri) は import しない:
                  # niri-flake 前提で config.lib.niri を参照するため。
                ];
                home-manager.users.shun = {
                  imports = [
                    ./homes/nixos/manaslu
                  ];
                };
              }
            ];
          };

          denali = inputs.nixpkgs.lib.nixosSystem {
            system = "x86_64-linux";
            modules = [
              ./systems/nixos/denali
              inputs.home-manager.nixosModules.home-manager
              {
                home-manager.useGlobalPkgs = true;
                home-manager.useUserPackages = true;
                home-manager.backupFileExtension = "bak";
                home-manager.extraSpecialArgs = {
                  inherit inputs;
                };
                home-manager.sharedModules = [
                  inputs.nix-index-database.homeModules.default
                ];
                home-manager.users.shun = {
                  imports = [
                    ./homes/nixos/denali
                  ];
                };
              }
            ];
          };
        };

        homeManagerModules.default = import ./modules/home-manager;
        homeConfigurations = {
          # WSL
          "shun2439@LAPTOP-N9FF5EU1" = self.lib.makeHomeManagerConfig {
            system = "x86_64-linux";
            username = "shun2439";
            modules = [
              ./modules/home-manager
            ];
          };
          "shun2439@kilimanjaro" = self.lib.makeHomeManagerConfig {
            system = "x86_64-linux";
            username = "shun2439";
            modules = [
              ./homes/nixos/kilimanjaro
            ];
          };
        };
      };
    };
}
