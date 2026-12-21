{
  description = "A Nix-flake-based Go development environment";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    playbook = {
      url = "github:Cody-W-Tucker/dev-templates";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:

    let
      goVersion = 26;

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forEachSupportedSystem =
        f:
        inputs.nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import inputs.nixpkgs {
              inherit system;
              overlays = [ inputs.self.overlays.default ];
            };
          }
        );

      scriptDir = ./scripts;
    in
    {
      overlays.default = final: prev: {
        go = final."go_1_${toString goVersion}";
      };

      packages = forEachSupportedSystem (
        { pkgs, system }:
        let
          lint = pkgs.writeShellApplication {
            name = "lint";
            runtimeInputs = [
              pkgs.git
              pkgs.go
              pkgs.golangci-lint
            ];
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            text = builtins.readFile (scriptDir + "/lint.sh");
          };
        in
        {
          inherit lint;
          turn-check = inputs.playbook.packages.${system}.playbook-turn-check;
          skills = inputs.playbook.packages.${system}.playbook-skills;
        }
      );

      checks = forEachSupportedSystem (
        { pkgs, system }:
        {
          playbook = pkgs.runCommandLocal "playbook-lint" { } ''
            cd ${self}
            ${inputs.playbook.packages.${system}.playbook-lint}/bin/playbook-lint
            touch $out
          '';
        }
        // inputs.playbook.lib.workaroundChecks {
          inherit pkgs;
          today = self.lastModifiedDate;
          workarounds =
            if builtins.pathExists ./workarounds.nix then import ./workarounds.nix { inherit pkgs; } else { };
          needs = if builtins.pathExists ./needs.nix then import ./needs.nix else { };
        }
      );

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            shellHook = ''
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash go nix
            '';

            packages = with pkgs; [
              inputs.playbook.packages.${system}.playbook-tools

              go

              gotools

              golangci-lint
            ];
          };
        }
      );
    };
}
