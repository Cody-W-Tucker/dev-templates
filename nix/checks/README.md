# nix/checks

This directory holds the playbook's own flake checks. Each `.nix` recipe is loaded by `nix/import-dir.nix` and exposed under `checks.<system>.<name>`; `nix flake show` lists them. The `all` check builds every other check here, and `.no-mistakes.yaml` runs it as the pipeline's lint command.

Build one check with `nix build --no-link .#checks.x86_64-linux.<name>` to see its failure details. `nix flake check` builds them too but also evaluates the rest of the flake's outputs, so lint runs `all` instead.

`needs-tree.json` and `needs-tree.txt` are fixtures for the `roots` check.

Read [Track workarounds and roots](../../docs/src/workarounds-and-roots.md) for the experience behind the `workarounds` and `roots` checks.
