# Check and ship a change

Your change travels in a worktree through review to a merge you approve.

## When review pauses for your answer

Review pauses when it meets a choice instead of a mistake. The agent brings the question to you in conversation, potentially before a pull request exists. The run waits for your answer.

An expired wait looks like a fault but is intended. You reattach with `project ship` and no arguments. The run continues without losing your change.

## Running a check

You run a noisy check with `project check -- <command>`. It keeps the full output in a private log. It prints the command's exact status and the log path as JSON. It then returns that same status.

A failure shows a short excerpt on stderr, not the whole log. The excerpt holds at most eight lines that mention an error or failure. Without such a line, it shows the end of the log. Open the log path for the full output.

`project check --flake <name>` builds the local flake check with that name. Nix reuses an already-built result. An invalid name is refused.

## Why a green pull request stays open

Green means the checks pass. It does not merge the change. Your approval covers the exact reviewed head.

When the pull request changes after review, the merge refuses. You review the new head before it merges. `project status` for one pull request shows the head and the matching merge command. `project finish` prints the `wt remove` command that clears the worktree and branch.

## Seeing every worktree

`project status --all [dirs...]` lists the worktrees in each directory you name. Without a directory, it lists the current one.

Each row shows the branch, goal, file state, integration state, path, and any matching open pull request. The starter column shows who started the branch when `project start` recorded it. It does not show who works in the worktree now.

The goal column shows a worker branch's goal, a goal's workers, and pending work recorded for a branch. A branch with none shows `-`. `project status` for one pull request shows the same goal information when recorded.

A branch started before recording shows `-` as its starter. Without a matching open pull request, the pull request and checks columns also show `-`.

For a matching pull request, the checks column counts ok, pending, and failed or other checks. `(remote head)` means the pull request rests on a different head than the local worktree.

`project finish` also rechecks live GitHub protection before it merges. Unverified or weakened protection blocks the merge, even when the checks are green. `project ship` warns in that case, but still submits your change.

A repository that cannot meet one protection requirement can declare a reasoned exception on its default branch. The status then reports protection as effective with that exception. When GitHub cannot enforce rulesets, `project finish` instead requires the latest run of each required check to have passed on the reviewed head.

## Parallel work on one goal branch

When a goal splits into pieces, parallel work on one goal branch is the default. You approve the split when a plan is requested. Each piece starts from the goal branch in its own worktree. The agent reviews each finished piece as it integrates and merges it into the goal branch locally.

A worker branch does not ship directly. `project ship` refuses it and names where to integrate it. A goal with unintegrated workers or recorded pending work also refuses. Pass `--force` to ship the branch directly despite either refusal.

The pipeline runs once, when the goal is done. `project ship` on the goal branch produces one pull request and one merge.

Problems from the pieces surface in that final run, not piece by piece. Reviewing each piece as it lands catches them earlier. Keep a goal to sprint-goal size, because review quality drops on very large diffs.

## What your approval covers

Your approval covers the request in your words and the decisions made along the way. No Mistakes owns the review, the checks, and the pull request itself. Before `project ship`, the agent runs none of the pipeline's checks. You hear what the pipeline ran and what passed from its run.

The shared pull request checks and repository protection stay one-time opt-ins. Your pull request then shows the required checks, normally two: the PR gate and independent CI. A declared `verify` exception leaves only the gate. [Protect a repository on GitHub](../../updates/2026-12-19-repository-protection.md) gives the adoption steps.

## Changing it

| To change | File |
| --- | --- |
| Ship command | [nix/packages/project.nix](../../nix/packages/project.nix) |
| Check command | [nix/packages/project-check.sh](../../nix/packages/project-check.sh) |
| Shared PR gate caller | [.github/workflows/pr-gate.yml](../../.github/workflows/pr-gate.yml) |
| Pull request checks caller | [.github/workflows/playbook-pr.yml](../../.github/workflows/playbook-pr.yml) |
| Daily protection audit | [.github/workflows/protection.yml](../../.github/workflows/protection.yml) |
| Finish protection check | [nix/packages/project-pr.sh](../../nix/packages/project-pr.sh) |
| Worktree overview | [nix/packages/project-pr.sh](../../nix/packages/project-pr.sh) |
| Goal branch start and integrate | [nix/packages/project-pr.sh](../../nix/packages/project-pr.sh) |
| Stack layers, restack and ship guards | [nix/packages/project-stack.sh](../../nix/packages/project-stack.sh) |
| Shared update caller | [.github/workflows/update-inputs.yml](../../.github/workflows/update-inputs.yml) |
