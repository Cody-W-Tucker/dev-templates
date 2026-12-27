# Dev templates and the playbook

Write for a developer working with coding agents in Nix flake repositories.

## What each page owes the reader

- `index.md`: Why does the playbook exist? How does the feedback loop work, and what principles hold it together?
- `start-template.md`: What do I get when I pick a template? What makes templates like Python or Astro different?
- `adopt-playbook.md`: What changes when I adopt or upgrade the playbook in an existing repository? What happens to comments and disabled rules?
- `harness-feedback.md`: What changes across my coding harnesses once I enable the playbook in Home Manager?
- `ship-changes.md`: How do changes move from worktree to merge, what pauses for my answer, and what runs automatically?
- `verify-changes.md`: How does the playbook prove changes right without accumulating unit-test suites?
- `workarounds-and-roots.md`: How do dated workarounds and recorded user needs keep temporary hacks and unexplained entry points from rotting?
- `add-manual.md`: How does a project keep a human-experience manual accurate, and when does the published book update?
- `integrations.md`: Which optional outside capabilities can the doctor offer, and what does each add?
- `feedback-loop.md`: How do misfiring checks, proven lessons and guidance checks flow back into the playbook?

Keep `README.md`, `index.md` and `SUMMARY.md` aligned with these questions. Leave CLI flags, commands and walkthroughs to skills and `--help`.

## Where to verify claims

- Check templates against `nix/templates.nix` and `src/*/flake.nix`. Template identifiers are not shell names.
- Check adoption and upgrades against `skills/playbook-bootstrap`, `skills/playbook-update`, `tools/playbook-comments/` and `tools/playbook-doctor/doctor.sh`.
- Check harness wiring against `nix/home-manager/default.nix`, `harness/playbook-harness/` and `harness/playbook-agent-shell/`.
- Check delivery, protection and scheduled updates against `starter/agents/AGENTS.md`, `skills/playbook-ship/references/ship.md` and `.github/workflows/`.
- Check verification against `skills/playbook-verify/SKILL.md`.
- Check workarounds and roots against `nix/workarounds.nix`, `nix/needs.nix` and `tools/playbook-roots/roots.sh`.
- Check integrations against `integrations/*/integration.json`.
- Check upstream feedback against `skills/playbook-report-issue/SKILL.md`, `skills/playbook-request-feature/SKILL.md` and `tools/playbook-lessons/`.
- Check manuals against `tools/playbook-docs/docs.sh`, `tools/playbook-docs/lint.py` and `.github/workflows/docs.yml`.

## Local validation

`nix build --no-link .#checks.x86_64-linux.docs` runs `playbook-docs check`. The `Playbook manual` workflow publishes from `main`.
