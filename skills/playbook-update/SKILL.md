---
name: playbook-update
description: Move this project to a newer playbook version and bring it back to the playbook's standards, treating every new finding as part of the update.
disable-model-invocation: true
---

# Update

Move the lock, then fix what the new version reports.
For most versions the lock is the whole update, and `nix flake update playbook` with passing checks needs no session like this one; use this skill when the checks or the doctor report something.
A project without a playbook input always runs the newest version, so it has no lock to move: start at the doctor, with `nix run github:Cody-W-Tucker/dev-templates#playbook-doctor`.

## Before you start

Confirm the project is in Git, the working tree is clean, and the checks pass at the current playbook version.
If they do not, fix that first in its own change, so the update shows only what the new version changed.

## Move the lock

Note the old revision's `lastModified` from `flake.lock`, then run `nix flake update playbook` and change nothing else.
Read what changed in the playbook between the old and new revisions: new lessons, changed messages, retired checks.
When a change needs every project to act, the playbook ships an update note for it in its `updates` directory, named by date; apply every note dated after the old revision, in order.
Generated workflow callers are pinned by commit SHA, not by `flake.lock`; when a note changes them, re-pin them with `project pr-workflow`, `project update-workflow`, `project docs-workflow` and `project audit-workflow` using the new revision.

## Reconcile the rules switched off

Moving the lock already brought in every new and changed rule, instruction and tool.
What is left is the rules this project switched off:

```sh
nix run --inputs-from . playbook#playbook-rules -- status
```

Show the person each row that asks for a decision and apply what they choose:

- A rule switched off that the playbook changed (`off-behind`): read the new rule in the playbook's `checks/rules` at the locked revision, check the recorded reason still holds against it, then `off <id> <reason>` again, which records the new version, or `on <id>` to run it.
- A switched-off rule the playbook retired (`off-retired`): `on <id>` removes the line.
- A copy of a playbook rule (`copy`): send what it changes home through `playbook-request-feature`, then delete it with its tests.
- A new language here (`missing`): `add <language>`, or leave it out.

## Meet the new version

Run `nix flake check` and `playbook-lint`, and fix every new finding in the code; none is switched off.
Then repeat the steps of `playbook-bootstrap` the change touches, following their guides in its `references` directory:

- New tools or changed wiring: run the doctor and follow `wire.md`.
- New lessons or new languages in the project: `fit.md`.
- A lesson that now catches comments already in the project: `no-comments.md`.
- Protection or workflow changes: follow the update note, re-pin the generated callers, set any required repository secrets, and run the doctor. Its `project protect --status` check is live; an offline `note` is not adoption, so repeat it when GitHub is reachable. Prove each required check on a pull request before a repository admin runs `project protect --apply` (or `--apply --team`), then confirm `project protect --status` passes (with `--team` when team protection is used); follow the update note for a declared `verify` exception. For a `UPDATE_PR_TOKEN` update pull request, route it through the pipeline or exempt only that dedicated automation in the PR gate for the same repository and exact update branch; never exempt Verify instead of declaring that exception.

## Prove it

Run `nix flake check` and the project's pipeline from a clean worktree, and confirm `project protect --status` passes live for a GitHub project (with `--team` when applicable); an unverified offline note is not full adoption.
Report the old and new revisions, what changed in the playbook, and what the project changed to meet it.
A person approves the update; this session does not.
