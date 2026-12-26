{
  description = "A Nix-flake-based Nix development environment";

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
      loadWorkarounds =
        if builtins.pathExists ./workarounds.nix then import ./workarounds.nix else _: { };
      needs = if builtins.pathExists ./needs.nix then import ./needs.nix else { };
      perSystem = lib.genAttrs supportedSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          formatter = pkgs.treefmt.withConfig {
            runtimeInputs = [
              pkgs.nixfmt
              pkgs.shfmt
            ];
            settings = {
              on-unmatched = "info";
              formatter = {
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
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash nix
            '';

            packages = [
              inputs.playbook.packages.${system}.playbook-tools
              pkgs.deadnix
              pkgs.nix-tree
              pkgs.nixd
              pkgs.cachix
              pkgs.nixfmt
              pkgs.statix
              pkgs.vulnix
            ];
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      packages = output "packages";
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
    };
}
