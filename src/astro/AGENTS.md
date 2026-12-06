# Agent instructions

This project started from the playbook `astro` template.

## Checks

- `playbook-lint` runs this project's rules, seeded from the playbook starter checks, such as no comments in TypeScript, JavaScript, Nix and shell files.
  It runs when an agent turn ends and in `nix flake check`; when it reports something, follow its message instead of working around it.
- `checks/rules` holds this project's rules, with their tests in `checks/tests`; `playbook-lint` also runs the tests.
  The ones carrying `metadata.playbook` were copied from the locked playbook when the dev shell first opened, and this project owns them: change one, delete it with its tests, or switch it off with `severity: off` and a `metadata.disabled` reason.
  `nix run --inputs-from . playbook#playbook-rules -- status` shows how each compares with the locked playbook.
- `ast-grep-ignore` is refused in any file a rule checks; change the code so the check passes.
- From a clean worktree, run `sh scripts/with-check-tools.sh setup` to install from `package-lock.json`. This does not need an approved `.envrc`. No Mistakes runs setup before Test and reuses those dependencies for lint and format.
- Run `sh scripts/with-check-tools.sh npm run lint`, `sh scripts/with-check-tools.sh npm run typecheck`, and `sh scripts/with-check-tools.sh npm run build` from the project root. A `Setup failed` message means the toolchain or dependencies failed before the check ran.

## Decisions

Code carries no comments.
Record a decision the project must keep in `docs/decisions.md`, one entry per decision with its reason.

## Reporting

- Before you report work done, check each thing the person asked for against evidence you opened in this session.
- Before a summary or a commit, read `git status` and the full diff of every changed path, not `--stat`, and name the files you changed.
- Report a check as passed only from its exit status and its output. Do not pipe it through `head` or `tail`, which hide the status; a check still running has not passed.

## Done

A change to a page is done when it has been used in a real browser at desktop (1440) and mobile (390) widths, with keyboard focus and reduced motion.

Temporary workarounds are declared in `workarounds.nix` with a reason, upstream, reviewBy, breaks, undo and files; `nix flake check` and the turn check warn with the removal steps once one is obsolete, past its review date or its probe stops reproducing.
