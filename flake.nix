{
  description = "Ready-made templates for easily creating flake-driven environments";

  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";

  outputs =
    { nixpkgs, ... }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      inherit (nixpkgs) lib;
      playbook = import ./nix/playbook.nix { inherit lib; };
      templates = import ./nix/templates.nix;
      workarounds = import ./nix/workarounds.nix;
      perSystem = lib.genAttrs supportedSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          scope = {
            inherit pkgs playbook templates;
            script = import ./nix/script.nix { inherit pkgs; };
            astGrep = import ./nix/ast-grep.nix { inherit pkgs playbook; };
          };
          call = lib.callPackageWith (pkgs // scope // packages);
          load = import ./nix/import-dir.nix { inherit lib call; };
          packages = load ./nix/packages;
        in
        {
          packages = packages // {
            default = packages.project;
          };
          checks = load ./nix/checks;
          devShells.default = call ./nix/dev-shell.nix { };
          formatter = pkgs.nixfmt;
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      inherit templates;
      devShells = output "devShells";
      formatter = output "formatter";
      packages = output "packages";
      checks = output "checks";
      skills = playbook.skills;
      homeManagerModules = {
        default = import ./nix/home-manager { packages = output "packages"; };
        workarounds = workarounds.module;
        needs = ./nix/needs.nix;
      };
      nixosModules = {
        workarounds = workarounds.module;
        needs = ./nix/needs.nix;
      };
      lib = {
        inherit (workarounds) workaround workaroundChecks workaroundProbes;
        denNeeds = import ./nix/den-needs.nix;
        turnCheck = import ./nix/turn-check.nix { packages = output "packages"; };
      };
    };
}
