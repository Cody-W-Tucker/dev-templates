# Context before lint

No Mistakes can now catch new tracked files under `plan`, `plans`, `archive` or `archives` before pushing. This needs Git history, which the sandboxed flake check cannot see.

## Apply it

1. Update the playbook input with `nix flake update playbook`.
2. Prepend `nix run --inputs-from . playbook#playbook-lint -- --context && ` to `commands.lint` in `.no-mistakes.yaml`.
3. Run the command in the worktree. It compares the index with the merge base of `HEAD` and `origin/HEAD` (default `origin/main`). Pass a base commit after `--context` for a different target.

Before removing a flagged file, verify that each outstanding item has shipped or is recorded in the issue tracker. If you cannot verify that, keep the work and ask the owner.

## GitHub backstop

Keep `.github/workflows/context.yml` from the locked playbook as the reusable `pull_request` workflow pinned to the full revision, passing `base-sha: ${{ github.event.pull_request.base.sha }}`, as the prune skill shows. It runs the same shared check when the pipeline cannot.
