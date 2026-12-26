# Check and ship a change

Every change travels in its own worktree through automated review, live verification, manual updates and lint before reaching an authorized squash-merge of the exact reviewed head.

## When review pauses for your answer

Review pauses only when it meets a real choice rather than a clear mistake. Your agent relays the question in conversation — sometimes before a pull request exists — and the run waits for your answer.

One warning skips the pause automatically: when the test gate only reports no live surface to drive locally and static checks passed, your agent approves it and the run continues.

An expired wait looks like a failure but is intended. Reattaching continues the same run without losing your branch or findings.

## Why a green pull request stays open

Green checks mean the pipeline passed, not that the change merged. Nothing merges without authorization, and the merge covers the exact reviewed head.

If another pull request merges first and leaves your green branch behind, No Mistakes rebases it onto the default branch, revalidates it and pushes the new head automatically. If a branch changes after review, merge refuses until the new head is reviewed.

After the merge lands, finishing prints a cleanup command for each worktree the merged work left behind. Run it and the worktree and its branch go only when they hold nothing the merge lacks. When they hold uncommitted files or commits outside the merge, it refuses and your agent asks you first.

## Stacked pull requests for multi-part work

When a change splits into pieces, each layer travels as its own small pull request stacked on the layer below it. You authorize the ordered layers when you ask for a plan.

Layers can be built in parallel and shipped bottom to top so every pull request shows only its own diff. Review catches issues piece by piece, and finishing from the top layer merges every layer together, one squashed commit per layer.

## What runs without you

Shared GitHub workflows are one-time opt-ins for each repository:

| Automation | What happens |
| --- | --- |
| Pull request checks | Every pull request runs the PR gate and independent CI; merging requires authorization and green runs on the exact reviewed head. |
| Repository protection | GitHub branch rulesets enforce pull requests, squash merges and required checks; a repository that cannot meet one requirement records a reasoned exception on its default branch. |
| Scheduled input updates | An opt-in workflow updates `flake.lock` on a schedule or manual dispatch, runs your flake checks and opens a pull request when inputs change. |

## What your authorization covers

Authorization covers the request in your words and any decisions made along the way; you or an agent you authorized merges the exact reviewed head. Before shipping, your agent runs the format and lint checks itself and leaves tests and other builds to the pipeline, then reports what the pipeline ran and passed.

## How it's built

- [Project CLI](../../tools/project/)
- [Ship skill](../../skills/playbook-ship/)
- [Reusable GitHub workflows](../../.github/workflows/)
- [Starter workflow callers](../../starter/github/)
- [Home Manager daemon wiring](../../nix/home-manager/default.nix)
