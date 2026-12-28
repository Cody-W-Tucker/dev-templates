# harness

This directory holds packages that are only useful once Home Manager installs them through `nix/home-manager/`. A package that a project also runs directly stays in `tools/` or `vendor/`, even when the module uses it too.

| Package | Purpose |
| --- | --- |
| `playbook-agent-shell` | Wraps Bash to run agent commands in the baseline runtime plus the project dev shell, never `.envrc`. |
| `playbook-harness` | Harness bridge for end-of-turn checks (`turn`), post-edit rule warnings (`edit`), and ast-grep diagnostics (`lsp`). |

## Also used by Home Manager

These stay where projects also run them:

- `playbook-lsp` in `tools/`
- `playbook-turn-check` in `tools/`
- `ratchet` in `vendor/`

Read [Wire your coding harnesses](../docs/src/harness-feedback.md) for the experience.
