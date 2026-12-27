# checks

This directory holds the playbook's shared ast-grep rules, their tests, and the lessons behind them.

Projects take the baseline by language in their own `checks/playbook.yml`. The locked playbook supplies the rules, so projects do not copy them. Local rules for one project stay beside their own config.

## Layout

| Path | Holds |
| --- | --- |
| `rules/<language>/` | Shared ast-grep rules, one YAML file per rule. |
| `tests/<language>/` | Valid and invalid cases for each rule. |
| `lessons/` | JSON records of the real failure behind each lesson. |
| `sgconfig.yml` | Rule directories and test config for this repository. |

## How it fits

`playbook-lint` loads the baseline rules named by a project's `checks/playbook.yml` plus the project's own `checks/rules/`. It also runs rule tests, checks workflow pipes, rejects `ast-grep-ignore`, and in Nix projects runs `nixperf lint`, failing on warnings.

`playbook-lessons check` validates lesson records and their mechanism paths. `playbook-rules` manages baseline languages and switched-off rules in a project.

Read [Adopt and update the playbook](../docs/src/adopt-playbook.md) and [Feed lessons back upstream](../docs/src/feedback-loop.md) for the experience.

## Commands

| Command | Purpose |
| --- | --- |
| `nix run .#playbook-lint` | Lint the repository with its resolved rules. |
| `nix run .#playbook-lessons -- check` | Validate lesson records and mechanism paths. |
| `nix build --no-link .#checks.x86_64-linux.rules` | Run rule tests and rule metadata checks. |
