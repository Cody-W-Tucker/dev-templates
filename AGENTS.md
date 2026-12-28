# dev-templates

Before editing, read [the shared instructions](starter/agents/AGENTS.md) for checks, delivery and reporting. This repository owns that file. Run its tools as `nix run .#<tool>` and use `nix develop . --command <command>` without loading `.envrc`. The Document step is the only writer of documentation: `docs/src/`, `README.md` files and skill text that a change makes false. Edit a skill yourself only when the request is about that skill. Document and Review run `nix run .#playbook-docs -- rules`.

A folder's `README.md` tells a person what the folder does. Its `AGENTS.md`, where present, tells an agent only what it needs when editing there: conventions, invariants, verification, and gotchas. Read it first.

## What belongs here

Read `STRATEGY.md` when scope is unclear. Ship proven mechanisms other projects can use unchanged. Keep adapters in the originating project and use neutral examples.

- `flake.nix` wires outputs. Folder recipes and tools live in `tools/`, `harness/`, `vendor/`, `integrations/`, and `nix/checks/`. Keep shell out of Nix strings: use `writeShellApplication` with `errexit` and `pipefail`.
- Prefer native linters. Add an ast-grep rule only for a recurring agent mistake with few false positives. See `checks/AGENTS.md`.
- Follow an existing `src/` template and `skills/playbook-bootstrap/references/wire.md`. See `src/AGENTS.md` and `skills/AGENTS.md`.
- Code carries no comments. Record lasting reasons in `STRATEGY.md` or the commit message.

## Verification

Drive the affected scenario. `.no-mistakes.yaml` lists the pipeline checks. See `docs/src/` for tool behavior.

## Playbook

Before your first edit in a session, run `nix run github:Cody-W-Tucker/dev-templates#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
