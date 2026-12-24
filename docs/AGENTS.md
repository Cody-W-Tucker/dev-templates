# Dev templates and the playbook

Write for a developer working with coding agents in Nix flake repositories.

## What each page owes the reader

- `index.md`: Why does the playbook exist? How does the feedback loop work, and what principles hold it together?
- `start-template.md`: What do I get when I pick a template? What makes templates like Python or Astro different?
- `adopt-playbook.md`: What changes in an existing project? Which findings ask for my decision, and which offers can I decline?
- `ship-changes.md`: How do changes move from worktree to merge? When does review pause, why does a green pull request stay open, and how do stacked pull requests work?
- `add-manual.md`: How does a project keep a human-experience manual accurate, and when does the published book update?

Keep `README.md`, `index.md` and `SUMMARY.md` aligned with these questions. Leave CLI flags, commands and walkthroughs to skills and `--help`.

## Where to verify claims

- Check templates against `nix/templates.nix` and `src/*/flake.nix`. Template identifiers are not shell names.
- Check adoption against `skills/playbook-bootstrap` and `tools/playbook-doctor/doctor.sh`. Distinguish optional integration offers from findings; declining an integration does not silence future offers.
- Check delivery against `starter/agents/AGENTS.md` and `skills/playbook-ship/references/ship.md`.
- Check manuals against `tools/playbook-docs/docs.sh`, `tools/playbook-docs/lint.py` and `.github/workflows/docs.yml`.

## Local validation

`nix build --no-link .#checks.x86_64-linux.docs` runs `playbook-docs check`. The `Playbook manual` workflow publishes from `main`.
