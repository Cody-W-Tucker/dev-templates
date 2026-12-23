# Check and ship a change

Your change travels in a worktree through review to a merge you approve.

## When review pauses for your answer

Review pauses when it meets a choice instead of a mistake. The agent brings the question to you in conversation, potentially before a pull request exists. The run waits for your answer.

One test warning does not pause for your answer. When the test gate only reports no live surface to drive locally and static checks passed, the agent approves it. The run continues without your answer.

An expired wait looks like a fault but is intended. You reattach with `project ship` and no arguments. The run continues without losing your change.

## Running a check

You run a noisy check with `project check -- <command>`. It keeps the full output in a private log. It prints the command's exact status and the log path as JSON. It then returns that same status.

A failure shows a short excerpt on stderr, not the whole log. The excerpt holds at most eight lines that mention an error or failure. Without such a line, it shows the end of the log. Open the log path for the full output.

`project check --flake <name>` builds the local flake check with that name. Nix reuses an already-built result. An invalid name is refused.

## Why a green pull request stays open

Green means the checks pass. It does not merge the change. Your approval covers the exact reviewed head.

When another pull request merges first, your green pull request can fall `BEHIND` and become unmergeable. No Mistakes rebases it onto the new default branch, runs its checks again, and pushes it again. You do not rebase or reship it by hand. [Green pull requests rebase when they fall behind](../../updates/2026-12-22-rebase-behind.md) gives the adoption steps for an existing project.

When a pull request changes after review, the merge refuses. You review the new head before it merges. In a stack, your approval covers every layer's exact reviewed head. `project status` in the top layer shows the head and the merge command for every layer, bottom to top. In a lower layer, status points you to the top layer and prints no merge command. `project finish` merges a stack together, one squashed commit per layer. It prints the `wt remove` commands that clear each worktree and branch.

## Seeing every worktree

`project status --all [dirs...]` lists the worktrees in each directory you name. Without a directory, it lists the current one.

Each row shows the branch, stack, file state, integration state, path, and any matching open pull request. The starter column shows who started the branch when `project start` recorded it. It does not show who works in the worktree now.

The stack column shows the layer below a branch, the layers above it, and pending work recorded for it. A branch with none shows `-`. `project status` for one pull request shows the same stack and pending information when recorded.

A branch started before recording shows `-` as its starter. Without a matching open pull request, the pull request and checks columns also show `-`.

For a matching pull request, the checks column counts ok, pending, and failed or other checks. `(remote head)` means the pull request rests on a different head than the local worktree.

`project finish` also rechecks live GitHub protection before it merges. Unverified or weakened protection blocks the merge, even when the checks are green. `project ship` warns in that case, but still submits your change.

A repository that cannot meet one protection requirement can declare a reasoned exception on its default branch. The status then reports protection as effective with that exception. In a stack, `project finish` always requires the latest run of each required check to have passed on every layer's reviewed head. When GitHub cannot enforce rulesets, the same requirement applies to a single pull request.

## Parallel work as stacked pull requests

When work splits into pieces, each piece is its own pull request stacked on the piece below it. You approve the ordered layers when a plan is requested. Each layer starts in its own worktree and builds only on the layers below it. Layers can be built in parallel and put in their place later. A layer built before the layer below existed takes its place with `project ship --base <layer-below>`. The layer below must already be shipped. Shipping the upper layer does not push the lower one.

`project stack` lists every layer's open pull request, draft state, base and head, bottom to top. A failed GitHub query marks that layer `PR unknown` instead of reporting no open pull request.

You ship bottom to top, one layer at a time. Each layer ships after the layer below it is pushed, and its pull request shows only that layer's diff. If the layer below lacks pushed commits, `project ship` refuses and names it. A layer with recorded pending dependent work also refuses. Pass `--force` to ship that layer despite the pending record.

The pipeline reviews each layer on its own, so problems surface piece by piece. `project finish` from the top layer merges every layer together. Keep each layer small enough to review on its own, because review quality drops on very large diffs.

## What your approval covers

Your approval covers the request in your words and the decisions made along the way. No Mistakes owns the review, the checks, and the pull request itself. Before `project ship`, the agent runs none of the pipeline's checks. You hear what the pipeline ran and what passed from its run.

The shared pull request checks and repository protection stay one-time opt-ins. Your pull request then shows the required checks, normally two: the PR gate and independent CI. A declared `verify` exception leaves only the gate. [Protect a repository on GitHub](../../updates/2026-12-19-repository-protection.md) gives the adoption steps.

## When an update restarts the daemon

With the playbook enabled in Home Manager on Linux, Home Manager runs the No Mistakes daemon. A switch that installs a new No Mistakes version restarts the daemon on that version. The restart interrupts a pipeline run in progress.

## Changing it

| To change | File |
| --- | --- |
| Ship command | [tools/project/default.nix](../../tools/project/default.nix) |
| Check command | [tools/project/project-check.sh](../../tools/project/project-check.sh) |
| Shared PR gate caller | [.github/workflows/pr-gate.yml](../../.github/workflows/pr-gate.yml) |
| Pull request checks caller | [.github/workflows/playbook-pr.yml](../../.github/workflows/playbook-pr.yml) |
| Printed pull request workflow caller | [starter/github/pr-workflow.yml](../../starter/github/pr-workflow.yml) |
| Reusable protection audit | [.github/workflows/protection.yml](../../.github/workflows/protection.yml) |
| Printed protection audit callers | [starter/github/audit-workflow.yml](../../starter/github/audit-workflow.yml), [starter/github/audit-workflow-team.yml](../../starter/github/audit-workflow-team.yml) |
| Finish protection check | [tools/project/project-pr.sh](../../tools/project/project-pr.sh) |
| Rebase a behind pull request | [.no-mistakes.yaml](../../.no-mistakes.yaml), [templates](../../src/) |
| No Mistakes daemon service | [nix/home-manager/default.nix](../../nix/home-manager/default.nix) |
| Worktree overview | [tools/project/project-pr.sh](../../tools/project/project-pr.sh) |
| Start a stack layer | [tools/project/project-pr.sh](../../tools/project/project-pr.sh) |
| Stack layers, restack and ship guards | [tools/project/project-stack.sh](../../tools/project/project-stack.sh) |
| Shared update caller | [.github/workflows/update-inputs.yml](../../.github/workflows/update-inputs.yml) |
| Printed update workflow caller | [starter/github/update-workflow.yml](../../starter/github/update-workflow.yml) |
| Test gate pause exception | [Starter agent instructions](../../starter/agents/AGENTS.md), [Ship skill reference](../../skills/playbook-ship/references/ship.md) |
