# Agent instructions

This project started from the playbook `astro` template.

## Checks

- `playbook-lint` runs the playbook starter checks, such as no comments in TypeScript, JavaScript, Nix and shell files.
  It runs when a Claude Code turn ends and in `nix flake check`; when it reports something, follow its message instead of working around it.
- `ast-grep-ignore` is refused; change the code so the check passes.
- From a clean worktree, run `sh scripts/with-check-tools.sh setup` to install from `package-lock.json`. This does not need an approved `.envrc`. No Mistakes runs setup before Test and reuses those dependencies for lint and format.
- Run `sh scripts/with-check-tools.sh npm run lint`, `sh scripts/with-check-tools.sh npm run typecheck`, and `sh scripts/with-check-tools.sh npm run build` from the project root. A `Setup failed` message means the toolchain or dependencies failed before the check ran.

## Decisions

Code carries no comments.
Record a decision the project must keep in `docs/decisions.md`, one entry per decision with its reason.

## Done

A change to a page is done when it has been used in a real browser at desktop (1440) and mobile (390) widths, with keyboard focus and reduced motion.
