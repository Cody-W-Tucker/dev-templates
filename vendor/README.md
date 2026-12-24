# vendor

This directory holds Nix recipes for third-party tools that the playbook packages itself. `nix/import-dir.nix` loads each directory's `default.nix` as a package, and the root `flake.nix` exposes it under `packages.<name>`.

| Package | Source | Purpose |
| --- | --- | --- |
| `nixperf` | GitHub commit | Lints Nix files for pathological evaluation patterns and profiles Nix evaluation performance. |
| `prettier` | nixpkgs | Markdown formatter exposed from the playbook lock. |
| `ratchet` | GitHub release | Compiles agent Markdown guidance into `PreToolUse` hooks and lints guidance files. |

`prettier` arrives with the locked playbook, so templates and projects format Markdown with the same version. `nixperf` ships in `playbook-tools` and runs by default in `playbook-lint`. `ratchet` runs from the Home Manager module and in `playbook-lint`.

Read [Start a project from a template](../docs/src/start-template.md) and [Wire your coding harnesses](../docs/src/harness-feedback.md) for the experience.
