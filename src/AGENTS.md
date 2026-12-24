# src

Read the root `AGENTS.md` first.

- Copy an existing template instead of starting from scratch. Follow `skills/playbook-bootstrap/references/wire.md`.
- Register each template with a lowercase, hyphenated name in `nix/templates.nix`. Put its purpose in the registry description and the shipping intent.
- Use FlakeHub nixpkgs `0.1` by default.
- Keep project instructions linked to the locked playbook: `AGENTS.md` points at `playbook-agents show`. Keep template-specific notes in that file.
- Keep each template's existing `flake.lock`. Never delete or rewrite one here.
- Files inside `src/<template>/` copy verbatim into new projects. Do not add a new `README.md` or `AGENTS.md` there. Existing `AGENTS.md` files are the generated project's instructions; leave them alone.
- Keep the baseline wired in every template: `playbook-tools` on the dev shell, `playbook-open` in the shell hook, and `playbook-lint` in flake checks.
- Also wire `packages.turn-check`, `.no-mistakes.yaml`, and `.envrc` with `use flake`.
- Turn checks evaluate. Lint and builds belong to No Mistakes.
- Verify a changed template with `nix develop` in its directory.
- Update `src/README.md` when the template registry changes.
