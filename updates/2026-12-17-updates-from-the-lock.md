# Moving the lock is the whole update

The playbook's rules already ran from the locked version. Its instructions and tools now do too, so after this one change `nix flake update playbook` brings everything.

- `AGENTS.md` carries a pointer to `playbook-agents show`, which prints the shared instructions of the version the project runs. The old seeded sections never updated.
- `playbook-tools` holds every tool a dev shell carries, and `playbook-open <languages>` everything its hook runs.
- A project no longer carries its own version of a playbook rule. `playbook-rules take`, `keep`, `diff` and `drop` are gone, and `playbook-lint` refuses a rule in `checks/rules` that has a playbook rule's id. Switching a rule off with a reason stays.
- A project without a playbook input is supported: its commands run `github:Cody-W-Tucker/dev-templates` directly.

## Apply it

1. Check that the input can move. Its url is `github:Cody-W-Tucker/dev-templates`, with no revision. An input still reading `Cognitive-Assistant?dir=playbook` fails to update, because the playbook left that repository.
2. In the default dev shell, replace the separate `playbook-*`, `project` and `prettier` packages with `inputs.playbook.packages.${system}.playbook-tools`, and the hook's `playbook-skills`, `playbook-agents init` and `playbook-rules init <languages>` lines with `${inputs.playbook.packages.${system}.playbook-tools}/bin/playbook-open <languages>`.
3. Run `nix run --inputs-from . playbook#playbook-agents -- adopt`. Delete each section it names wherever it repeats the playbook, and keep what is particular to this project.
4. Delete any copy of a playbook rule `playbook-lint` names, with its tests, and offer what it changed through `playbook-request-feature`.
5. Run `playbook-doctor`.
