# Check and ship a change

Ship a change through a worktree. The dev shell carries the `project` command for the run.

## Run the checks

1. Run `nix flake check` from the project root.
2. Run `nix develop . --command check` to verify template evaluation only.

The first command runs the playbook rules with your rules in `checks/rules`.

## Ship with `project`

1. Run `project start feat/my-change` to create the worktree.
2. Commit the change in the worktree.
3. Run `project ship "what the user asked for"` to submit it.
4. Run `project ship --intent-file <path>` when the intent needs a paragraph.
5. Run `project ship` with no arguments to reattach after an expired wait.
6. Run `project finish <PR-number> <full-reviewed-head-SHA>` after review to merge.

The merge refuses when the pull request changes after review. `project status` prints the head SHA and the exact `finish` command.

## Opt into the shared workflows

1. Follow [Enable the shared PR gate](../../updates/2026-12-04-pr-workflow.md) to gate pull requests.
2. Follow [Update flake inputs every week](../../updates/2026-12-06-update-workflow.md) to open weekly update requests.

Both stay one-time opt-ins.

## Changing it

| To change | File |
| --- | --- |
| Ship command | [nix/packages/project.nix](../../nix/packages/project.nix) |
| Shared PR gate caller | [.github/workflows/pr-gate.yml](../../.github/workflows/pr-gate.yml) |
| Shared update caller | [.github/workflows/update-inputs.yml](../../.github/workflows/update-inputs.yml) |
