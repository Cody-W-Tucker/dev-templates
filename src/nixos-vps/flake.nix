{
  description = "A Nix-flake-based NixOS VPS development environment";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    systemd-nix = {
      url = "https://flakehub.com/f/lucperkins/systemd.nix/0.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };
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

      serverModules = [
        inputs.sops-nix.nixosModules.sops
        inputs.playbook.nixosModules.workarounds
        {
          key = "systemd-nix";
          imports = [ inputs.systemd-nix.nixosModules.default ];
        }
        { playbook.today = self.lastModifiedDate; }
        ./modules
      ];

      hostEntries = if builtins.pathExists ./hosts then builtins.readDir ./hosts else { };
      hostNames = builtins.filter (name: hostEntries.${name} == "directory") (
        builtins.attrNames hostEntries
      );

      hostFiles =
        name:
        let
          dir = ./hosts + "/${name}";
        in
        map (file: dir + "/${file}") (
          lib.filter (lib.hasSuffix ".nix") (lib.attrNames (builtins.readDir dir))
        );

      scriptDir = ./scripts;

      perSystem = lib.genAttrs supportedSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          mkScript =
            name: runtimeInputs: file:
            pkgs.writeShellApplication {
              inherit name runtimeInputs;
              bashOptions = [
                "errexit"
                "nounset"
                "pipefail"
              ];
              text = builtins.readFile file;
            };

          vps-add-host = mkScript "vps-add-host" [
            pkgs.age
            pkgs.coreutils
            pkgs.git
            pkgs.gnused
            pkgs.jq
            pkgs.mkpasswd
            pkgs.openssh
            pkgs.sops
            pkgs.ssh-to-age
            pkgs.yq-go
          ] (scriptDir + "/vps-add-host.sh");

          vps-deploy = mkScript "vps-deploy" [
            pkgs.nixos-rebuild
            pkgs.openssh
          ] (scriptDir + "/vps-deploy.sh");

          vps-tailscale = mkScript "vps-tailscale" [ pkgs.openssh ] (scriptDir + "/vps-tailscale.sh");

          vps-tunnel = mkScript "vps-tunnel" [
            pkgs.cloudflared
            pkgs.coreutils
            pkgs.git
            pkgs.jq
            pkgs.sops
          ] (scriptDir + "/vps-tunnel.sh");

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
          // inputs.playbook.lib.workaroundProbes self.nixosConfigurations
          // lib.mapAttrs' (name: host: lib.nameValuePair "host-${name}" host.config.system.build.toplevel) (
            lib.filterAttrs (_: host: host.pkgs.stdenv.hostPlatform.system == system) self.nixosConfigurations
          );

          devShells.default = pkgs.mkShellNoCC {
            packages = [
              pkgs.age
              pkgs.git
              pkgs.mkpasswd
              pkgs.nixos-rebuild
              pkgs.sops
              pkgs.ssh-to-age
              vps-add-host
              vps-deploy
              vps-tailscale
              vps-tunnel
              inputs.playbook.packages.${system}.playbook-tools
              pkgs.deadnix
              pkgs.nix-tree
            ];

            shellHook = ''
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash nix
              echo "Add a server: vps-add-host <name> root@<ip>"
              echo "Deploy: vps-deploy <name> <user>@<address> [build-host]"
              echo "Join the tailnet once: vps-tailscale <name> <user>@<address>"
              echo "Publish vps.cloudflared.ingress: vps-tunnel <name>"
              echo "Edit secrets: sops secrets/<name>.yaml"
            '';
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      nixosModules.default.imports = serverModules;

      nixosConfigurations = lib.genAttrs hostNames (
        name:
        lib.nixosSystem {
          modules =
            serverModules
            ++ hostFiles name
            ++ [
              { networking.hostName = lib.mkDefault name; }
            ];
        }
      );

      packages = output "packages";
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
    };
}
