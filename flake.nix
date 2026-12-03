{
  description = "Ready-made templates for easily creating flake-driven environments";

  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";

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
      modelInvocableSkills = [
        "playbook-report-issue"
        "playbook-request-feature"
      ];
      lib = inputs.nixpkgs.lib;
      source =
        files:
        lib.fileset.toSource {
          root = ./.;
          fileset = lib.fileset.unions files;
        };
      skillSources = lib.mapAttrs (
        name: _:
        let
          dir = ./skills + "/${name}";
        in
        "${
          source ([ dir ] ++ lib.optional (builtins.pathExists (dir + "/rules")) ./checks/rules)
        }/skills/${name}"
      ) (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./skills));
      skillDirs = lib.concatStringsSep " " (lib.attrValues skillSources);
      lessonsDir = "${
        source [
          (lib.fileset.difference ./. (lib.fileset.fileFilter (file: file.hasExt "md") ./.))
          ./skills
        ]
      }/lessons";
    in
    {
      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default =
            let
              getSystem = "SYSTEM=$(nix eval --impure --raw --expr 'builtins.currentSystem')";
              forEachDir = exec: ''
                for dir in */; do
                  if [ ! -f "''${dir}flake.nix" ]; then
                    continue
                  fi
                  (
                    cd "''${dir}"

                    ${exec}
                  )
                done
              '';

              script =
                name: runtimeInputs: text:
                pkgs.writeShellApplication {
                  inherit name runtimeInputs text;
                  bashOptions = [
                    "errexit"
                    "pipefail"
                  ];
                };
            in
            pkgs.mkShellNoCC {
              packages =
                with pkgs;
                [
                  (script "build" [ ] ''
                    ${getSystem}

                    ${forEachDir ''
                      echo "building ''${dir}"
                      nix build ".#devShells.''${SYSTEM}.default"
                    ''}
                  '')
                  (script "check" [ nixfmt ] (forEachDir ''
                    echo "checking ''${dir}"
                    if grep -q "playbook" flake.nix; then
                      nix flake check --all-systems --no-build --no-write-lock-file --override-input playbook "path:$(cd .. && pwd)"
                    else
                      nix flake check --all-systems --no-build --no-write-lock-file
                    fi
                  ''))
                  (script "format" [ nixfmt ] ''
                    git ls-files '*.nix' | xargs nix fmt
                  '')
                  (script "check-formatting" [ nixfmt ] ''
                    git ls-files '*.nix' | xargs nixfmt --check
                  '')
                ]
                ++ [ self.formatter.${system} ];
            };
        }
      );

      formatter = forEachSupportedSystem ({ pkgs, ... }: pkgs.nixfmt);

      skills = skillSources;

      checks = forEachSupportedSystem (
        { pkgs, system }:
        {
          rules = pkgs.runCommandLocal "playbook-rules" { nativeBuildInputs = [ pkgs.ast-grep ]; } ''
            cd ${./checks}
            ast-grep test --skip-snapshot-tests
            touch $out
          '';

          lint = pkgs.runCommandLocal "playbook-lint" { } ''
            cd ${
              source [
                (lib.fileset.difference (lib.fileset.unions [
                  ./flake.nix
                  ./checks
                  ./scripts
                  ./astro
                  ./nixos-vps
                ]) (lib.fileset.fileFilter (file: file.hasExt "md") ./.))
              ]
            }
            ${self.packages.${system}.playbook-lint}/bin/playbook-lint flake.nix checks scripts astro nixos-vps
            touch $out
          '';

          skills = pkgs.runCommandLocal "playbook-skills" { } ''
            for dir in ${skillDirs}; do
              name=$(basename "$dir")
              file="$dir/SKILL.md"
              if [ ! -f "$file" ]; then
                echo "skills/$name has no SKILL.md, so no harness can load it." >&2
                exit 1
              fi
              if [ "$(head -n 1 "$file")" != "---" ] || ! grep -qx "name: $name" "$file"; then
                echo "skills/$name/SKILL.md must open with frontmatter whose name is $name, or harnesses load it under the wrong name." >&2
                exit 1
              fi
              if ! grep -q '^description: .' "$file"; then
                echo "skills/$name/SKILL.md needs a description; it is all a harness shows before the skill is invoked." >&2
                exit 1
              fi
              case " ${toString modelInvocableSkills} " in
                *" $name "*)
                  if ! grep -qx 'disable-model-invocation: false' "$file"; then
                    echo "skills/$name/SKILL.md must set disable-model-invocation: false, because the agent doing the work is the one that notices when to offer it." >&2
                    exit 1
                  fi
                  ;;
                *)
                  if ! grep -qx 'disable-model-invocation: true' "$file"; then
                    echo "skills/$name/SKILL.md must set disable-model-invocation: true. A loop skill runs only when a person invokes it, so the agent doing the work never runs the flywheel in its own session." >&2
                    exit 1
                  fi
                  ;;
              esac
            done
            touch $out
          '';

          lessons = pkgs.runCommandLocal "playbook-lessons" { } ''
            ${self.packages.${system}.playbook-lessons}/bin/playbook-lessons check --dir ${lessonsDir}
            touch $out
          '';

          formatting = pkgs.runCommandLocal "playbook-formatting" { nativeBuildInputs = [ pkgs.nixfmt ]; } ''
            cd ${
              source [
                ./flake.nix
                ./astro/flake.nix
                (lib.fileset.fileFilter (file: file.hasExt "nix") ./nixos-vps)
              ]
            }
            nixfmt --check flake.nix astro/flake.nix $(find nixos-vps -name '*.nix')
            touch $out
          '';
        }
      );

      packages = forEachSupportedSystem (
        { pkgs, ... }:
        let
          astGrepConfig = pkgs.writeText "playbook-sgconfig.yml" ''
            ruleDirs:
              - ${./checks/rules}
          '';
          sgPrelude = ''
            PLAYBOOK_RULES=${./checks/rules}
            PLAYBOOK_SGCONFIG=${astGrepConfig}
          ''
          + builtins.readFile ./scripts/sgconfig.sh;
          sgInputs = [
            pkgs.ast-grep
            pkgs.coreutils
            pkgs.diffutils
            pkgs.git
          ];
        in
        rec {
          playbook-lint = pkgs.writeShellApplication {
            name = "playbook-lint";
            runtimeInputs = sgInputs ++ [ pkgs.gnugrep ];
            text = sgPrelude + ''
              fix=()
              if [ "''${1:-}" = --fix ]; then
                fix=(--update-all)
                shift
              fi
              if [ "$#" -eq 0 ]; then
                set -- .
              fi
              status=0
              ast-grep scan --config "$(playbook_sgconfig)" "''${fix[@]}" "$@" || status=$?
              if grep -rnIE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.direnv --exclude-dir=dist '(#|//|/[*])[[:space:]]*ast-grep-ignore' "$@"; then
                echo "ast-grep-ignore switches a playbook check off. Change the code so the check passes instead." >&2
                status=1
              fi
              exit "$status"
            '';
          };

          playbook-lsp = pkgs.writeShellApplication {
            name = "playbook-lsp";
            runtimeInputs = sgInputs;
            text = sgPrelude + ''
              exec ast-grep lsp --config "$(playbook_sgconfig)"
            '';
          };

          playbook-turn-check = pkgs.writeShellApplication {
            name = "playbook-turn-check";
            runtimeInputs = [
              pkgs.jq
              playbook-lint
            ];
            text = ''
              input=$(cat || true)
              if [ "$(jq -r '.stop_hook_active // false' <<<"$input" 2>/dev/null)" = "true" ]; then
                exit 0
              fi
              if ! report=$(playbook-lint 2>&1); then
                printf '%s\n' "$report" >&2
                exit 2
              fi
            '';
          };

          playbook-doctor = pkgs.writeShellApplication {
            name = "playbook-doctor";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.gawk
              pkgs.git
              pkgs.gnugrep
              pkgs.gnused
              pkgs.jq
            ];
            text = ''
              PLAYBOOK_RULES=${./checks/rules}
            ''
            + builtins.readFile ./scripts/languages.sh
            + builtins.readFile ./scripts/playbook-doctor.sh;
          };

          playbook-comments = pkgs.writeShellApplication {
            name = "playbook-comments";
            runtimeInputs = sgInputs ++ [
              pkgs.jq
              pkgs.util-linux
            ];
            text = sgPrelude + builtins.readFile ./scripts/playbook-comments.sh;
          };

          playbook-lessons = pkgs.writeShellApplication {
            name = "playbook-lessons";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.jq
              pkgs.util-linux
            ];
            text = ''
              PLAYBOOK_LESSONS=${lessonsDir}
            ''
            + builtins.readFile ./scripts/playbook-lessons.sh;
          };

          playbook-fit = pkgs.writeShellApplication {
            name = "playbook-fit";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.gawk
              pkgs.git
              pkgs.gnused
            ];
            text = ''
              PLAYBOOK_RULES=${./checks/rules}
              PLAYBOOK_TESTS=${./checks/tests}
            ''
            + builtins.readFile ./scripts/languages.sh
            + builtins.readFile ./scripts/playbook-fit.sh;
          };

          playbook-skills = pkgs.writeShellApplication {
            name = "playbook-skills";
            runtimeInputs = [
              pkgs.coreutils
              pkgs.findutils
              pkgs.git
              pkgs.gnugrep
            ];
            text = ''
              if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
                echo "playbook-skills: not in a Git repository, so the loop skills were not linked." >&2
                exit 0
              fi
              exclude=$(git -C "$root" rev-parse --path-format=absolute --git-path info/exclude)
              mkdir -p "$(dirname "$exclude")"
              touch "$exclude"
              for target in .agents/skills .claude/skills; do
                mkdir -p "$root/$target"
                find "$root/$target" -maxdepth 1 -type l -name 'playbook-*' -delete
                for skill in ${skillDirs}; do
                  name=$(basename "$skill")
                  if [ -e "$root/$target/$name" ]; then
                    echo "playbook-skills: $target/$name is not a playbook link. Remove it so the skill matches the locked playbook version." >&2
                    exit 1
                  fi
                  ln -s "''${skill%/}" "$root/$target/$name"
                done
                if ! grep -qxF "/$target/playbook-*" "$exclude"; then
                  printf '/%s/playbook-*\n' "$target" >>"$exclude"
                fi
              done
            '';
          };

          default = dvt;
          dvt = pkgs.writeShellApplication {
            name = "dvt";
            bashOptions = [
              "errexit"
              "pipefail"
            ];
            text = ''
              if [ -z "''${1}" ]; then
                echo "no template specified"
                exit 1
              fi

              TEMPLATE=$1

              nix \
                --experimental-features 'nix-command flakes' \
                flake init \
                --template \
                "https://flakehub.com/f/Cody-W-Tucker/dev-templates/0.1#''${TEMPLATE}"
            '';
          };
        }
      );
    }

    //

      {
        templates = rec {
          default = empty;

          astro = {
            path = ./astro;
            description = "Astro development environment";
          };

          bun = {
            path = ./bun;
            description = "Bun development environment";
          };

          elixir = {
            path = ./elixir;
            description = "Elixir development environment";
          };

          empty = {
            path = ./empty;
            description = "Empty dev template that you can customize at will";
          };

          go = {
            path = ./go;
            description = "Go (Golang) development environment";
          };

          nix = {
            path = ./nix;
            description = "Nix development environment";
          };

          nextjs = {
            path = ./nextjs;
            description = "Next.js development environment";
          };

          nixos-vps = {
            path = ./nixos-vps;
            description = "NixOS VPS configuration with deploy and secrets";
          };

          node = {
            path = ./node;
            description = "Node.js development environment";
          };

          python = {
            path = ./python;
            description = "Python development environment";
          };

          shell = {
            path = ./shell;
            description = "Shell script development environment";
          };

          swi-prolog = {
            path = ./swi-prolog;
            description = "Swi-prolog development environment";
          };
        };
      };
}
