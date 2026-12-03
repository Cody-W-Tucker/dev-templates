---
name: playbook-update
description: Move this project to a newer playbook version and bring it back to the playbook's standards, treating every new finding as part of the update.
disable-model-invocation: true
---

# Update

A playbook update brings new and changed lessons; the project is not updated until it meets them.

## Before you start

Confirm the project is in Git, the working tree is clean, and the checks pass at the current playbook version.
If they do not, fix that first in its own change, so the update shows only what the new version changed.

## Move the lock

Note the old revision's `lastModified` from `flake.lock`, then run `nix flake update playbook` and change nothing else.
Read what changed in the playbook between the old and new revisions: new lessons, changed messages, retired checks.
When a change needs every project to act, the playbook ships an update note for it in its `updates` directory, named by date; apply every note dated after the old revision, in order.

## Meet the new version

Run `nix flake check` and `playbook-lint`, and fix every new finding in the code; none is switched off.
Then repeat the steps of `playbook-bootstrap` the change touches, following their guides in its `references` directory:

- New tools or changed wiring: run the doctor and follow `wire.md`.
- New lessons or new languages in the project: `fit.md`.
- A lesson that now catches comments already in the project: `no-comments.md`.

## Prove it

Run `nix flake check` and the project's pipeline from a clean worktree.
Report the old and new revisions, what changed in the playbook, and what the project changed to meet it.
A person approves the update; this session does not.
