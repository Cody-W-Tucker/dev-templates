{
  description = "A Nix-flake-based Elixir development environment";

  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
  };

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
      overlays.default = final: prev: rec {

        erlang = final.beam.interpreters.erlang_27;

        pkgs-beam = final.beam27Packages;

        elixir = pkgs-beam.elixir_1_17;

      };

      packages = forEachSupportedSystem (
        { pkgs, system }:
        let
          turn-lint = pkgs.writeShellApplication {
            name = "turn-lint";
            runtimeInputs = [
              pkgs.git
              pkgs.elixir
            ];
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            text = builtins.readFile (scriptDir + "/turn-lint.sh");
          };
        in
        {
          turn-check = inputs.playbook.lib.turnCheck {
            inherit pkgs;
            steps = [ turn-lint ];
          };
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
          workarounds = import ./workarounds.nix { inherit pkgs; };
          needs = import ./needs.nix;
        }
      );

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            shellHook = ''
              ${inputs.playbook.packages.${system}.playbook-skills}/bin/playbook-skills
              ${inputs.playbook.packages.${system}.playbook-agents}/bin/playbook-agents init
              ${inputs.playbook.packages.${system}.playbook-rules}/bin/playbook-rules init bash elixir nix
            '';

            packages =
              with pkgs;
              [
                inputs.playbook.packages.${system}.playbook-lint
                inputs.playbook.packages.${system}.playbook-lsp
                inputs.playbook.packages.${system}.playbook-roots
                inputs.playbook.packages.${system}.project

                elixir

                git

                nodejs_22
              ]
              ++ pkgs.lib.optionals pkgs.stdenv.isLinux (
                with pkgs;
                [
                  gigalixir
                  inotify-tools
                  libnotify
                ]
              )
              ++ pkgs.lib.optionals pkgs.stdenv.isDarwin (
                with pkgs;
                [
                  terminal-notifier
                ]
              );
          };
        }
      );
    };
}
