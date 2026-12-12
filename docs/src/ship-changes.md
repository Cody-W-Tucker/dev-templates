# Check and ship a change

Each adopted template's dev shell carries `project` from that project's own playbook lock. It matches what that project's `AGENTS.md` tells the agent.

## Run the checks

From the project root, run `nix flake check` to run every check, including the playbook rules and your own rules in `checks/rules`. To verify template flake evaluation only, run `nix develop . --command check`.

## Ship with `project`

Create a worktree for the change from the latest default branch:

```shell
project start feat/my-change
```

Commit there, never in the primary checkout. Then submit:

```shell
project ship "what the user asked for"
```

If the intent runs to a paragraph, pass it as a file with `project ship --intent-file <path>`. State the request in the user's words plus the decisions made along the way. If the wait for a run expires, run `project ship` with no arguments to reattach. No Mistakes owns the pull request and its review.

After review, a maintainer merges with `project finish <PR-number> <full-reviewed-head-SHA>`. If the PR changes after review, the merge is refused. `project status` prints the head SHA and the exact `finish` command for it.

## Opt into the shared workflows

To gate pull requests with the shared checks, follow [Enable the shared PR gate](../../updates/2026-12-04-pr-workflow.md). To open a weekly flake-input update pull request, follow [Update flake inputs every week](../../updates/2026-12-06-update-workflow.md). Both are one-time opt-ins.
