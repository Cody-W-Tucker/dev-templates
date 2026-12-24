# integrations

Read the root `AGENTS.md` first.

- Each integration is a directory named by its `id`, holding `integration.json` and a `default.nix` package recipe. Root `flake.nix` loads directories with `default.nix` as `packages.<id>`.
- Validate `integration.json` with `nix run .#playbook-integrations -- check`. The check enforces required fields, `status` values, `applies.file`, and an `applies.jq` expression.
- `playbook.nix` reads every `integration.json` for offers and skill linking. It skips records with `status: retired`; keep the record and recipe instead of deleting them.
- An integration covers an outside tool that fits only some projects. Keep adapters for a downstream project in that project; the record and package stay neutral.
- When the package ships a skill, install it at `$out/share/skills/<skill>` and name that skill in `integration.json`.
- Update `integrations/README.md` when an integration is added, retired, or changes status.
- Verify the package build and run `playbook-integrations check`. The pipeline runs lint and builds.
