# nix

This directory holds the flake plumbing, modules, and checks behind the playbook's outputs.

The root `flake.nix` wires outputs and loads recipes from `tools/`, `harness/`, `vendor/`, `integrations/`, and `nix/checks/` through `import-dir.nix`. `playbook.nix` holds shared paths, source filters, packaged skills, lesson metadata, and integration metadata.

## Layout

| Path | Purpose |
| --- | --- |
| `playbook.nix` | Shared paths, source file sets, skill bundles, lessons, and integration lists. |
| `import-dir.nix` | Loads `.nix` files and directories with `default.nix` as `callPackage` recipes. |
| `script.nix` | Builds a `writeShellApplication` tool from script files with `errexit` and `pipefail`. |
| `ast-grep.nix` | Shared environment and helpers for rule tools. |
| `templates.nix` | Registry of template directories and descriptions exposed as `templates`. |
| `turn-check.nix` | Builds a project's `turn-check` package, with optional extra steps. |
| `workarounds.nix` | Home Manager and NixOS module for dated workarounds and probes. |
| `needs.nix` | NixOS and Home Manager module aliasing `playbook.needs` to Kintsugi's needs. |
| `dev-shell.nix`, `dev-shell.sh` | Playbook development shell tools and commands. |
| `checks/` | Flake checks evaluated by `nix flake check`. See `checks/README.md`. |
| `home-manager/` | Home Manager module that wires coding harnesses and the No Mistakes daemon. See `home-manager/README.md`. |

## Development shell commands

| Command | Purpose |
| --- | --- |
| `nix develop . --command format` | Format tracked Nix files with `nixfmt`. |
| `nix develop . --command check-formatting` | Check tracked Nix file formatting. |
| `nix develop . --command check` | Run `nix flake check --no-build` in every template under `src/`. |
| `nix develop . --command build` | Build each template's default dev shell. |

Read [Wire your coding harnesses](../docs/src/harness-feedback.md) and [Track workarounds and roots](../docs/src/workarounds-and-roots.md) for the experience.
