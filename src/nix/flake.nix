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
        in
        {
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
              pkgs.lorri
              pkgs.niv
              pkgs.nixfmt
              pkgs.statix
              pkgs.vulnix
              pkgs.haskellPackages.dhall-nix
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
    };
}
