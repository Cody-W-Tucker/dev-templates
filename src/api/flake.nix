{
  description = "An HTTP API described by OpenAPI, served by Go and run by systemd";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
    codegen = {
      url = "https://flakehub.com/f/lucperkins/codegen-openapi/0.1";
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
      goVersion = 26;
      name = "my-api";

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
          inherit (inputs.codegen.lib.mkCodegen pkgs) openapi;
          spec = openapi.spec {
            inherit name;
            src = ./api;
          };
          server = openapi.generate {
            inherit spec;
            generators = [
              (openapi.plugins.oapiCodegen {
                package = "api";
                out = "internal/api";
                generate = {
                  models = true;
                  stdHttpServer = true;
                  strictServer = true;
                };
              })
            ];
          };
          client = openapi.generate {
            inherit spec;
            name = "${name}-client";
            generators = [ (openapi.plugins.openapiTypescript { out = "client"; }) ];
          };
          generate = openapi.syncApp { generated = server; };
          package = pkgs.buildGoModule {
            pname = name;
            version = "0.1.0";
            src = pkgs.runCommandLocal "${name}-source" { } ''
              cp -r ${
                lib.fileset.toSource {
                  root = ./.;
                  fileset = lib.fileset.unions [
                    ./go.mod
                    ./go.sum
                    (lib.fileset.fileFilter (file: file.hasExt "go") ./.)
                  ];
                }
              } $out
              chmod -R u+w $out
              cp -r ${server}/. $out/
            '';
            vendorHash = "sha256-Pe/q+x1Tmh33j1i3hXlg/1gudch2yPD92HS3o4jMOBo=";
            env.CGO_ENABLED = 0;
            postInstall = "mv $out/bin/api $out/bin/${name}";
            meta.mainProgram = name;
          };
          api-breaking = pkgs.writeShellApplication {
            name = "api-breaking";
            runtimeInputs = [
              pkgs.git
              pkgs.gnutar
              pkgs.oasdiff
            ];
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            text = builtins.readFile (scriptDir + "/api-breaking.sh");
          };
          lint = pkgs.writeShellApplication {
            name = "lint";
            runtimeInputs = [
              generate
              pkgs.git
              pkgs.go
              pkgs.golangci-lint
            ];
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            runtimeEnv.CGO_ENABLED = 0;
            text = builtins.readFile (scriptDir + "/lint.sh");
          };
          formatter = pkgs.treefmt.withConfig {
            runtimeInputs = [
              pkgs.go
              pkgs.nixfmt
              pkgs.shfmt
            ];
            settings = {
              on-unmatched = "info";
              formatter = {
                gofmt = {
                  command = "gofmt";
                  options = [ "-w" ];
                  includes = [ "*.go" ];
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
            inherit
              api-breaking
              client
              generate
              lint
              ;
            default = package;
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
            api-valid = openapi.validate spec;
            api-lint = openapi.lint { inherit spec; };
            service = pkgs.testers.runNixOSTest {
              name = "${name}-service";
              nodes.machine = {
                imports = [ self.nixosModules.default ];
                services.${name}.enable = true;
              };
              testScript = ''
                machine.wait_for_unit("${name}.service")
                machine.wait_until_succeeds("curl --fail --silent http://127.0.0.1:8080/health")
              '';
            };
          }
          // inputs.playbook.lib.workaroundChecks {
            inherit pkgs needs;
            today = self.lastModifiedDate;
            workarounds = loadWorkarounds { inherit pkgs; };
          };

          devShells.default = pkgs.mkShellNoCC {
            env.CGO_ENABLED = 0;

            shellHook = ''
              ${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open bash go nix
            '';

            packages = [
              inputs.playbook.packages.${system}.playbook-tools
              pkgs.go
              pkgs.gotools
              pkgs.golangci-lint
              api-breaking
              generate
            ];
          };
        }
      );
      output = name: lib.mapAttrs (_: outputs: outputs.${name}) perSystem;
    in
    {
      overlays.default = final: _prev: {
        go = final."go_1_${toString goVersion}";
      };

      nixosModules.default = import ./service.nix {
        inherit name;
        inherit (self) packages;
        inherit (inputs) systemd-nix;
      };

      packages = output "packages";
      checks = output "checks";
      devShells = output "devShells";
      formatter = output "formatter";
    };
}
