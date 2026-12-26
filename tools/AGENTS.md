# tools

Read the root `AGENTS.md` first.

- Each tool lives in `tools/<name>/` with a `default.nix` recipe and its scripts. `nix/import-dir.nix` loads it with `callPackage`, and the directory name becomes `packages.<name>`.
- Put shared shell helpers in `tools/lib/`. A tool lists the helpers it uses in its `files` list. `nix/script.nix` concatenates them into one script, so files carry no shebang.
- Keep shell out of Nix strings. Build tools with `nix/script.nix` or `writeShellApplication` with `errexit` and `pipefail`.
- Add a shared tool to `tools/playbook-tools/default.nix` so project shells receive it. Add setup behavior to `playbook-open` through the tool it calls.
- Update the table in `tools/README.md` when you add, rename, or remove a tool.
- Verify an edited tool by running its scenario. The pipeline runs lint and builds.
