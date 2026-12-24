# checks

Read the root `AGENTS.md` first.

- Prefer native linters. Add an ast-grep rule only for a recurring agent mistake with few false positives.
- Keep one copy of each shared rule at `checks/rules/<language>/<id>.yml`.
- Keep its cases at `checks/tests/<language>/<id>-test.yml` and its lesson at `checks/lessons/<lesson>.json`.
- Set `metadata.lesson` on every rule. Do not set `metadata.playbook`; `nix/checks/rules.nix` refuses it here.
- Start trials at `severity: hint` with lesson status `new`.
- Projects select baseline rules by language in their own `checks/playbook.yml`. Never copy playbook rules into a project.
- Rule loaders read only `*.yml` and `*.yaml` files under the rule directories. Helper docs belong at this folder's root.
- Verify with `nix run .#playbook-lint`, `nix run .#playbook-lessons -- check`, and the `rules` flake check.
