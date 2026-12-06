# Agent instructions

This project started from the playbook `node` template.

## Checks

- `playbook-lint` runs this project's rules, seeded from the playbook starter checks, such as no comments in TypeScript, JavaScript, Nix and shell files.
  It runs when an agent turn ends and in `nix flake check`; when it reports something, follow its message instead of working around it.
- `checks/rules` holds this project's rules, with their tests in `checks/tests`; `playbook-lint` also runs the tests.
  The ones carrying `metadata.playbook` were copied from the locked playbook when the dev shell first opened, and this project owns them: change one, delete it with its tests, or switch it off with `severity: off` and a `metadata.disabled` reason.
  `nix run --inputs-from . playbook#playbook-rules -- status` shows how each compares with the locked playbook.
- `ast-grep-ignore` is refused in any file a rule checks; change the code so the check passes.

## Decisions

Code carries no comments.
Record a decision the project must keep in `docs/decisions.md`, one entry per decision with its reason.

## Reporting

- Before you report work done, check each thing the person asked for against evidence you opened in this session.
- Before a summary or a commit, read `git status` and the full diff of every changed path, not `--stat`, and name the files you changed.
- Report a check as passed only from its exit status and its output. Do not pipe it through `head` or `tail`, which hide the status; a check still running has not passed.

## Done

A change is done when `nix flake check` and the project's own tests pass.

Temporary workarounds are declared in `workarounds.nix` with a reason, upstream, reviewBy, breaks, undo and files; `nix flake check` and the turn check warn with the removal steps once one is obsolete, past its review date or its probe stops reproducing.
