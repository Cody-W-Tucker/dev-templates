{
  description = "A Nix-flake-based Nix development environment";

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
            pkgs = import inputs.nixpkgs { inherit system; };
          }
        );
    in
    {
      packages = forEachSupportedSystem (
        { system, ... }:
        {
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
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash nix
            '';

            packages = with pkgs; [
              inputs.playbook.packages.${system}.playbook-tools
              deadnix
              nix-tree

              nixd
              cachix
              lorri
              niv
              nixfmt
              statix
              vulnix
              haskellPackages.dhall-nix
            ];
          };
        }
      );
    };
}
