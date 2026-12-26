{
  description = "A Nix-flake-based Next.js development environment";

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
          mkScript =
            name: file:
            pkgs.writeShellApplication {
              inherit name;
              bashOptions = [
                "errexit"
                "pipefail"
              ];
              text = builtins.readFile file;
            };

          nextjs-init = mkScript "nextjs-init" (scriptDir + "/nextjs-init.sh");
          formatter = pkgs.treefmt.withConfig {
            runtimeInputs = [
              pkgs.nixfmt
              pkgs.prettier
              pkgs.shfmt
            ];
            settings = {
              on-unmatched = "info";
              formatter = {
                nixfmt = {
                  command = "nixfmt";
                  includes = [ "*.nix" ];
                };
                prettier = {
                  command = "prettier";
                  options = [ "--write" ];
                  includes = [
                    "*.js"
                    "*.jsx"
                    "*.ts"
                    "*.tsx"
                    "*.mjs"
                    "*.cjs"
                    "*.json"
                    "*.jsonc"
                    "*.css"
                  ];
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

          devShells = {
            check = pkgs.mkShellNoCC {
              packages = [ pkgs.nodejs ];
            };

            default = pkgs.mkShellNoCC {
              packages = [
                inputs.playbook.packages.${system}.playbook-tools
                pkgs.nodejs
                pkgs.pnpm
                pkgs.yarn
                pkgs.git
                nextjs-init
              ];

              shellHook = ''
                ${
                  inputs.playbook.packages.${system}.playbook-tools
                }/bin/playbook-open bash nix javascript typescript tsx
                if [ -f package.json ] && [ ! -d node_modules ]; then
                  echo "Installing dependencies..."
                  npm install
                  echo ""
                fi

                if [ -f next.config.js ] || [ -f next.config.mjs ] || [ -f next.config.ts ]; then
                  echo "Next.js: npm run dev | build | start"
                  echo "Lint: npm run lint | format"
                else
                  echo "Run: nextjs-init"
                fi
              '';
            };
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      overlays.default = _final: prev: rec {
        inherit (prev) nodejs;
        yarn = prev.yarn.override { inherit nodejs; };
      };

      packages = output "packages";
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
    };
}
