# Check and ship a change

Every change travels in its own worktree through automated review, live verification, manual updates and lint before reaching a merge you approve.

## When review pauses for your answer

Review pauses only when it meets a real choice rather than a clear mistake. Your agent relays the question in conversation — sometimes before a pull request exists — and the run waits for your answer.

One warning skips the pause automatically: when the test gate only reports no live surface to drive locally and static checks passed, your agent approves it and the run continues.

An expired wait looks like a failure but is intended. Reattaching continues the same run without losing your branch or findings.

## Why a green pull request stays open

Green checks mean the pipeline passed, not that the change merged. Nothing merges without your approval, and your approval covers the exact reviewed head.

If another pull request merges first and leaves your green branch behind, No Mistakes rebases it onto the default branch, revalidates it and pushes the new head automatically. If a branch changes after review, merge refuses until the new head is reviewed.

## Stacked pull requests for multi-part work

When a change splits into pieces, each layer travels as its own small pull request stacked on the layer below it. You approve the ordered layers when you ask for a plan.

Layers can be built in parallel and shipped bottom to top so every pull request shows only its own diff. Review catches issues piece by piece, and finishing from the top layer merges every layer together, one squashed commit per layer.

## What your approval covers

Your approval covers the request in your words and any decisions made along the way. Before shipping, your agent skips checks the pipeline already owns and reports what the pipeline ran and passed.

Shared pull request checks and GitHub branch protection are one-time opt-ins. A repository that cannot meet one protection requirement can record a reasoned exception on its default branch; otherwise unverified or weakened protection blocks the merge even when checks are green.

On Linux with Home Manager enabled, upgrading No Mistakes restarts its daemon automatically, which interrupts any pipeline run currently in flight.

## How it's built

- [Project CLI](../../tools/project/)
- [Ship skill](../../skills/playbook-ship/)
- [Reusable GitHub workflows](../../.github/workflows/)
- [Starter workflow callers](../../starter/github/)
- [No Mistakes daemon service](../../nix/home-manager/default.nix)
