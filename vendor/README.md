# vendor

This directory holds Nix recipes for third-party tools that the playbook packages itself. `nix/import-dir.nix` loads each directory's `default.nix` as a package, and the root `flake.nix` exposes it under `packages.<name>`.

| Package | Source | Purpose |
| --- | --- | --- |
| `prettier` | nixpkgs | Markdown formatter exposed from the playbook lock. |
| `ratchet` | GitHub release | Compiles agent Markdown guidance into `PreToolUse` hooks and lints guidance files. |

`prettier` arrives with the locked playbook, so templates and projects format Markdown with the same version. `nixperf` is not vendored: the root `flake.nix` takes it from the locked `nixperf` flake input and exposes it as `packages.nixperf`. It ships in `playbook-tools` and runs by default in `playbook-lint`. `ratchet` runs from the Home Manager module and in `playbook-lint`.

Read [Start a project from a template](../docs/src/start-template.md) and [Wire your coding harnesses](../docs/src/harness-feedback.md) for the experience.
