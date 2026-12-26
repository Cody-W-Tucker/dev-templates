{
  description = "A Nix-flake-based Elixir development environment";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    # nixperf: ignore[PERF078]
    playbook = {
      url = "github:Cody-W-Tucker/dev-templates";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, ... }@inputs:

    let
      inherit (inputs.nixpkgs) lib;
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      scriptDir = ./scripts;
      loadWorkarounds =
        if builtins.pathExists ./workarounds.nix then import ./workarounds.nix else _: { };
      needs = if builtins.pathExists ./needs.nix then import ./needs.nix else { };
      perSystem = lib.genAttrs supportedSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system}.extend inputs.self.overlays.default;
          lint = pkgs.writeShellApplication {
            name = "lint";
            runtimeInputs = [
              pkgs.git
              pkgs.elixir
            ];
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            text = builtins.readFile (scriptDir + "/lint.sh");
          };
          formatter = pkgs.treefmt.withConfig {
            runtimeInputs = [
              pkgs.elixir
              pkgs.nixfmt
              pkgs.shfmt
            ];
            settings = {
              on-unmatched = "info";
              formatter = {
                mix-format = {
                  command = "mix";
                  options = [ "format" ];
                  includes = [
                    "*.ex"
                    "*.exs"
                  ];
                };
                nixfmt = {
                  command = "nixfmt";
                  includes = [ "*.nix" ];
                };
                shfmt = {
                  command = "shfmt";
                  options = [
                    "--write"
                    "--indent"
                    "2"
                    "--case-indent"
                  ];
                  includes = [
                    "*.sh"
                    "*.bash"
                  ];
                };
              };
            };
          };
        in
        {
          inherit formatter;

          packages = {
            inherit lint;
            turn-check = inputs.playbook.packages.${system}.playbook-turn-check;
            skills = inputs.playbook.packages.${system}.playbook-skills;
          };

          checks = {
            playbook = pkgs.runCommandLocal "playbook-lint" { } ''
              cd ${self}
              ${inputs.playbook.packages.${system}.playbook-lint}/bin/playbook-lint
              touch $out
            '';
            formatting = formatter.check self;
          }
          // inputs.playbook.lib.workaroundChecks {
            inherit pkgs needs;
            today = self.lastModifiedDate;
            workarounds = loadWorkarounds { inherit pkgs; };
          };

          devShells.default = pkgs.mkShellNoCC {
            shellHook = ''
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash elixir nix
            '';

            packages = [
              inputs.playbook.packages.${system}.playbook-tools
              pkgs.elixir
              pkgs.git
              pkgs.nodejs_22
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.isLinux [
              pkgs.gigalixir
              pkgs.inotify-tools
              pkgs.libnotify
            ]
            ++ pkgs.lib.optionals pkgs.stdenv.isDarwin [
              pkgs.terminal-notifier
            ];
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      overlays.default = final: _prev: rec {

        erlang = final.beam.interpreters.erlang_27;

        pkgs-beam = final.beam27Packages;

        elixir = pkgs-beam.elixir_1_17;

      };

      packages = output "packages";
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
    };
}
