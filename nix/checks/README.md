# nix/checks

This directory holds the playbook's own flake checks. Each check is loaded by `nix/import-dir.nix` and exposed under `checks.<system>.<name>`.

## Checks

| Check | What it verifies |
| --- | --- |
| `agents` | Fails when an `AGENTS.md` outside `starter/agents/` gives a delivery step outside a "When you start a change for the person:" paragraph, or copies a paragraph of the shared instructions or a skill. |
| `budgets` | Keeps each `AGENTS.md` and shared instruction file within 4096 bytes and each `SKILL.md` within 6144. |
| `docs` | Builds the manual with `playbook-docs check` and enforces the writing rules. |
| `formatting` | Checks `.nix` files in the playbook source with `nixfmt`. |
| `lessons` | Runs `playbook-lessons check` over lesson records and mechanism paths. |
| `lint` | Runs `deadnix`, `statix` and `playbook-lint` over repository scripts, rules, skills, and config. |
| `roots` | Tests root and need evaluation plus `needs-tree.jq` rendering. |
| `rules` | Runs `ast-grep test` and checks every rule has `metadata.lesson` and no `metadata.playbook`. |
| `skills` | Checks every skill has `SKILL.md` frontmatter and the right model-invocation flag. |
| `workarounds` | Tests workaround warnings, probe checks, and the probe wrapper. |

`needs-tree.json` and `needs-tree.txt` are fixtures for the `roots` check.

## Commands

| Command | Purpose |
| --- | --- |
| `nix build --no-link .#checks.x86_64-linux.<name>` | Build one check and see its failure details. |
| `nix flake check` | Evaluate and build every flake check. |

Read [Track workarounds and roots](../../docs/src/workarounds-and-roots.md) for the experience behind the `workarounds` and `roots` checks.
