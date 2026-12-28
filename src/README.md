# src

This directory holds the playbook's starter flake templates. `nix flake init -t` and `nix flake new -t` copy a template directory verbatim into a new project.

## Templates

| Template | Purpose | Initialize in the current directory |
| --- | --- | --- |
| `api` | HTTP API from an OpenAPI contract, with a Go server and a systemd service | `nix flake init -t github:Cody-W-Tucker/dev-templates#api` |
| `astro` | Astro development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#astro` |
| `bun` | Bun development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#bun` |
| `elixir` | Elixir development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#elixir` |
| `empty` | Empty template to customize | `nix flake init -t github:Cody-W-Tucker/dev-templates#empty` |
| `go` | Go development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#go` |
| `nix` | Nix development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#nix` |
| `nextjs` | Next.js development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#nextjs` |
| `nixos-vps` | NixOS VPS configuration with deploy and secrets | `nix flake init -t github:Cody-W-Tucker/dev-templates#nixos-vps` |
| `node` | Node.js development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#node` |
| `python` | Python development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#python` |
| `shell` | Shell script development environment | `nix flake init -t github:Cody-W-Tucker/dev-templates#shell` |

Create a new project directory instead:

```sh
nix flake new -t github:Cody-W-Tucker/dev-templates#python my-project
```

Swap `python` for any identifier in the table.

## What every template wires in

Each template gives a new project a Nix dev shell for its language with the playbook baseline ready:

- `playbook-tools` on the dev shell and `playbook-open` in its shell hook.
- `playbook-lint` in the flake checks.
- `packages.turn-check` for the end-of-turn evaluation.
- `AGENTS.md` with a pointer to the locked playbook instructions.
- `.no-mistakes.yaml` for the PR pipeline.
- `.envrc` with `use flake` and the FlakeHub nixpkgs `0.1` input.

Template files are the new project's files. Existing `AGENTS.md` files carry project-specific agent instructions, and `src/nixos-vps/README.md` documents the VPS workflow.

Read [Start a project from a template](../docs/src/start-template.md) for the experience.
