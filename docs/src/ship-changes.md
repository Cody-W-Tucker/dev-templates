# Check and ship a change

Every change travels in its own worktree through automated review, live verification, manual updates and lint before reaching an authorized squash-merge of the exact reviewed head.

## When review pauses for your answer

Review pauses only when it meets a real choice rather than a clear mistake. Your agent relays the question in conversation — sometimes before a pull request exists — and the run waits for your answer.

One warning skips the pause automatically: when the test gate only reports no live surface to drive locally and static checks passed, your agent approves it and the run continues.

An expired wait looks like a failure but is intended. Reattaching continues the same run without losing your branch or findings.

## Why a green pull request stays open

Green checks mean the pipeline passed, not that the change merged. When checks pass, your agent gives you a review link comparing the whole change with the default branch. Nothing merges without authorization, and the merge covers the exact reviewed head.

If another pull request merges first and leaves your green branch behind, No Mistakes rebases it onto the default branch, revalidates it and pushes the new head automatically. If a branch changes after review, merge refuses until the new head is reviewed.

After the merge lands, finishing prints a cleanup command for each worktree the merged work left behind. Run it and the worktree and its branch go only when they hold nothing the merge lacks. When they hold uncommitted files or commits outside the merge, it refuses and your agent asks you first.

## Sprints for multi-part goals

A multi-part or cross-repo goal runs as a sprint by default. Your main agent is the orchestrator and gives each part to its own subagent.

Each part is built in its own worktree from the sprint branch and stays on it. A sprint status command lists each part, its pull request and its state, with merged parts shown as merged.

Each part ships through a light review run aimed at the sprint branch, without the lint step. When its checks pass, it merges into the sprint branch without waiting for your answer. Repository gates still run on every part.

Decisions answered on part pull requests carry into the sprint run as settled, so review does not re-raise them. When the sprint ships, unmerged parts are listed and shipping continues. A merged part that landed after the branch was synced is named and left out until you sync and ship again. One pull request then carries the sprint into the default branch. That sprint pull request waits for your review and authorization.

## Stacked pull requests when you ask for layers

Use a stack when you ask for separately reviewed, ordered layers. You also use one when you add to work whose pull request is still open, outside a sprint part. Each layer then travels as its own small pull request stacked on the layer below it.

Layers can be built in parallel and shipped bottom to top so every pull request shows only its own diff. Review catches issues piece by piece, and finishing from the top layer merges every layer together, one squashed commit per layer. For a stack, the review link covers the whole stack from the default branch, and your agent also lists each layer's pull request link.

## What runs without you

Shared GitHub workflows are one-time opt-ins for each repository:

| Automation | What happens |
| --- | --- |
| Pull request checks | Every pull request runs the PR gate. Independent CI and the manual build run only for pull requests into the default branch. Merging requires authorization and green runs on the exact reviewed head. |
| Repository protection | GitHub branch rulesets enforce pull requests, squash merges and required checks; a repository that cannot meet one requirement records a reasoned exception on its default branch. |
| Scheduled input updates | An opt-in workflow updates `flake.lock` on a schedule or manual dispatch and runs your flake checks. When inputs change, it opens a pull request, as a draft when the check fails. The run stays red until a later passing run makes the pull request ready. A failed update fails the run and opens no pull request. |

## What your authorization covers

Authorization covers the request in your words and any decisions made along the way; you or an agent you authorized merges the exact reviewed head. Formatting happens at the end of each turn and lint only checks in the pipeline, so your agent reports what the pipeline ran and passed.

## How it's built

- [Project CLI](../../tools/project/)
- [Ship skill](../../skills/playbook-ship/)
- [Reusable GitHub workflows](../../.github/workflows/)
- [Starter workflow callers](../../starter/github/)
- [Home Manager daemon wiring](../../nix/home-manager/default.nix)
