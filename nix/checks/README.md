# nix/checks

This directory holds the playbook's own flake checks. Each check is loaded by `nix/import-dir.nix` and exposed under `checks.<system>.<name>`. The `all` check builds every other check here, so a new recipe is picked up without editing `.no-mistakes.yaml`.

## Checks

| Check | What it verifies |
| --- | --- |
| `all` | Builds every other check in this directory; `.no-mistakes.yaml` runs it as the pipeline's lint command. |
| `agents` | Fails when an `AGENTS.md` outside `starter/agents/` gives a delivery step outside a "When you start a change for the person:" paragraph, or copies a paragraph of the shared instructions or a skill. |
| `budgets` | Keeps each `AGENTS.md` and shared instruction file within 4096 bytes and each `SKILL.md` within 6144. |
| `docs` | Builds the manual with `playbook-docs check` and enforces the writing rules. |
| `formatting` | Checks `.nix` files in the playbook source with `nixfmt`. |
| `lessons` | Runs `playbook-lessons check` over lesson records and mechanism paths. |
| `lint` | Runs `deadnix`, `statix` and `playbook-lint` over repository scripts, rules, skills, workflows, and config. |
| `roots` | Tests root and need evaluation plus `needs-tree.jq` rendering. |
| `rules` | Runs `ast-grep test` and checks every rule has `metadata.lesson` and no `metadata.playbook`. |
| `skills` | Checks every skill has `SKILL.md` frontmatter and the right model-invocation flag. |
| `workarounds` | Tests workaround warnings, probe checks, and the probe wrapper. |

`needs-tree.json` and `needs-tree.txt` are fixtures for the `roots` check.

## Commands

| Command | Purpose |
| --- | --- |
| `nix build --no-link .#checks.x86_64-linux.<name>` | Build one check and see its failure details. |
| `nix build --no-link .#checks.x86_64-linux.all` | Build every check, as the pipeline's lint step does. |
| `nix flake check` | Evaluate and build every flake check, plus every template, package, dev shell and module. |

Read [Track workarounds and roots](../../docs/src/workarounds-and-roots.md) for the experience behind the `workarounds` and `roots` checks.
