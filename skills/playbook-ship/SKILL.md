---
name: playbook-ship
description: Use before writing any repository file (including in a worktree or as a subagent) to choose the delivery route, before any commit, merge or push, whenever work is multi-part or cross-repo and splits into stacked pull requests, when the person adds to work whose pull request is still open, and when submitting, monitoring or finishing a change through project ship.
disable-model-invocation: false
---

# Ship

Choose the route before the first write, commit, push or merge, split multi-part work into stacked pull requests, and carry each change through review and merge.
`project guide [route|stack|ship]` prints these guides from this skill.

## Route

Read [route](./references/route.md) before writing any repository file, committing, pushing or merging, including in a worktree or as a subagent.
Never edit the primary checkout: every change reaches the default branch through a pull request.

## Stack

Read [stack](./references/stack.md) when work splits into more than one reviewable change, or when a layer needs restacking.

## Ship

Read [ship](./references/ship.md) when a committed branch is ready to submit, or when checking on, reattaching to, or finishing a pull request or a stack.
