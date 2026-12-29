# integrations

This directory holds optional tools that projects opt into. Each integration is offered only where its record applies, and adopting it stays a small dev-shell addition.

## Integrations

| Integration | Status | Applies to | What it adds |
| --- | --- | --- | --- |
| `ghost` | trial | Astro and Next.js projects | Brand and voice guidance in `.ghost/`, pulled only when a task needs it. |
| `langfuse` | settled | Projects with the playbook flake input | An agent skill and CLI to query harness traces in your Langfuse deployment. |
| `starsling` | trial | Projects with the playbook flake input | Three audit skills for slow, wasteful or exploitable GitHub Actions workflows. |
| `tear` | trial | JavaScript services and queues | Stateful and concurrent action-model runs with replay tokens. |

Each directory holds `integration.json` with the record and `default.nix` with the package recipe. The package exposes its program and may install its skills under `$out/share/skills/<name>`.

`playbook-integrations` lists and validates records. The doctor prints an `offer` line when `applies.file` exists and `applies.jq` matches. `playbook-skills` links the integration skills when its package is in the dev shell.

Read [Add optional integrations](../docs/src/integrations.md) for the experience.

## Commands

| Command | Purpose |
| --- | --- |
| `nix run .#playbook-integrations -- list` | List integration records, status, and review dates. |
| `nix run .#playbook-integrations -- check` | Validate every `integration.json`. |
| `nix run .#playbook-integrations -- run` | Run checks for integrations whose `ready` file exists. |
