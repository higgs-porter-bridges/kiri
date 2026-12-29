{
  description = "Frosted-glass Wayland desktop shell for Niri built with Quickshell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    {
      self,
      nixpkgs,
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          kiri = pkgs.callPackage ./package.nix { };
        in
        {
          inherit kiri;
          default = kiri;
        }
      );

      nixosModules = {
        kiri = import ./module.nix { inherit self; };
        default = self.nixosModules.kiri;
      };

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          inherit (nixpkgs) lib;

          evalModule =
            extraModules:
            (lib.nixosSystem {
              inherit system;
              modules = [
                self.nixosModules.default
                {
                  boot.loader.grub.enable = false;
                  fileSystems."/".device = "nodev";
                  system.stateVersion = "25.05";
                }
              ]
              ++ extraModules;
            }).config;

          standaloneCfg = evalModule [
            {
              programs.kiri = {
                enable = true;
                bar.width = 42;
                clock.use24Hour = false;
              };
            }
          ];

          themixCfg = evalModule [
            {
              options.themix = {
                enable = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                };
                resolved = lib.mkOption {
                  type = lib.types.attrsOf lib.types.anything;
                  default = { };
                };
              };

              config = {
                themix = {
                  enable = true;
                  resolved = {
                    colors = {
                      background = "#1a1b26";
                      foreground = "#c0caf5";
                      accent = "#7aa2f7";
                      hover = "#292e42";
                      muted = "#565f89";
                    };
                    fonts = {
                      sansSerif.name = "Inter";
                      monospace.name = "JetBrainsMono Nerd Font";
                    };
                    opacity.terminal = 0.65;
                  };
                };

                programs.kiri.enable = true;
              };
            }
          ];
        in
        {
          package = self.packages.${system}.kiri;

          fmt =
            pkgs.runCommand "kiri-check-fmt"
              {
                nativeBuildInputs = [ pkgs.nixfmt ];
              }
              ''
                find ${self} -type f -name '*.nix' -exec nixfmt --check {} +
                touch $out
              '';

          module-standalone = pkgs.runCommand "kiri-check-module-standalone" { } ''
            grep -q 'barWidth: 42' ${standaloneCfg.programs.kiri.finalPackage.configDir}/services/Config.qml
            grep -q 'clock24h: false' ${standaloneCfg.programs.kiri.finalPackage.configDir}/services/Config.qml
            touch $out
          '';

          module-themix = pkgs.runCommand "kiri-check-module-themix" { } ''
            grep -q 'accent: "#7aa2f7"' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Colors.qml
            grep -q 'sel1: "#292e42"' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Colors.qml
            grep -q 'comment: "#565f89"' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Colors.qml
            grep -q 'glassAlpha: 0.65' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Config.qml
            grep -q 'fontSans: "Inter"' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Config.qml
            grep -q 'fontMono: "JetBrainsMono Nerd Font"' ${themixCfg.programs.kiri.finalPackage.configDir}/services/Config.qml
            touch $out
          '';
        }
      );
    };
}
