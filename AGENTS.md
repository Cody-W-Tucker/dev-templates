# dev-templates

Before editing, read [the shared instructions](starter/agents/AGENTS.md) for checks, delivery and reporting. This repository owns that file. Run its tools as `nix run .#<tool>` and use `nix develop . --command <command>` without loading `.envrc`. The Document step owns `docs/src/` and the reader-facing README. Document and Review run `nix run .#playbook-docs -- rules`.

## What belongs here

Read `STRATEGY.md` when scope is unclear. Ship proven mechanisms other projects can use unchanged. Keep adapters in the originating project and use neutral examples. Aim for a lock update alone; when adoption needs more, add a dated migration in `updates/`.

- `flake.nix` wires outputs. `tools/<name>/`, `vendor/<name>/`, `integrations/<name>/` and `nix/checks/` hold recipes loaded with `callPackage`. Share paths in `nix/playbook.nix`. Keep shell out of Nix strings: use `writeShellApplication` with `errexit` and `pipefail`. Put tool scripts and assets in `tools/<name>/`, shared helpers in `tools/lib/`, and check scripts in `nix/checks/`.
- Add shared tools to `playbook-tools` and setup to `playbook-open`. Install harness integration once through `nix/home-manager/`. Turn checks evaluate; lint and builds belong to No Mistakes.
- Prefer native linters. Add an ast-grep rule only for a recurring agent mistake with few false positives. Keep one copy in `checks/rules/<language>/`, cases in `checks/tests/<language>/` and its `metadata.lesson` in `checks/lessons/`. Start trials at `severity: hint` and status `new`. Projects select rules via `checks/playbook.yml`.
- Follow an existing `src/` template and `skills/playbook-bootstrap/references/wire.md`. Register lowercase, hyphenated names in `nix/templates.nix`, retain template flake locks and include the template's purpose in the shipping intent. Use FlakeHub nixpkgs `0.1` by default. Keep project instructions linked to the locked Playbook.
- Code carries no comments. Record lasting reasons in `STRATEGY.md` or the commit message.

## Verification

Drive the affected scenario. Before submission run `format`, `check-formatting`, `check` and `build` in the dev shell. Verify changed templates with `nix develop` in their directories. `.no-mistakes.yaml` lists the pipeline checks. See `docs/src/` for tool behavior.
