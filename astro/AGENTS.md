# Agent instructions

This project started from the playbook `astro` template.

## Checks

- `playbook-lint` runs the playbook starter checks, such as no comments in TypeScript, JavaScript, Nix and shell files.
  It runs when a Claude Code turn ends and in `nix flake check`; when it reports something, follow its message instead of working around it.
- `ast-grep-ignore` is refused; change the code so the check passes.
- The project's own checks are `npm run lint`, `npx astro check` and `npm run build`.

## Decisions

Code carries no comments.
Record a decision the project must keep in `docs/decisions.md`, one entry per decision with its reason.

## Done

A change to a page is done when it has been used in a real browser at desktop (1440) and mobile (390) widths, with keyboard focus and reduced motion.
