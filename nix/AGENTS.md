# nix

Read the root `AGENTS.md` first.

- `flake.nix` passes scope values to recipes through `callPackage`. Add a new shared value there and in `playbook.nix` when more than one recipe needs it.
- Keep shared paths in `nix/playbook.nix`; do not repeat path lists in individual recipes.
- Keep shell out of Nix strings. Use `nix/script.nix` or `writeShellApplication` with `errexit` and `pipefail`, and keep the script text in files.
- `import-dir.nix` loads only `*.nix` regular files and directories with `default.nix`. Root `README.md` and `AGENTS.md` files are safe beside recipes.
- Put flake checks in `nix/checks/` and check helper scripts there too. Turn checks evaluate; lint and builds belong to No Mistakes.
- Install harness integration once through `nix/home-manager/`, with the packages only it installs in `harness/`. A template or project wires only the package references it needs.
- Verify an output with `nix eval` while editing. The pipeline runs lint and builds; run the affected flake check when one changes.
