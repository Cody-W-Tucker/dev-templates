---
name: playbook-ship
description: Use before writing any repository file (including in a worktree or as a subagent) to choose the delivery route, before any commit, merge or push, whenever work is multi-part or cross-repo (a sprint) or splits into stacked pull requests, when the person adds to work whose pull request is still open, and when submitting, monitoring or finishing a change through project ship.
disable-model-invocation: false
---

# Ship

Choose the route before the first write, commit, push or merge, deliver multi-part or cross-repo goals as a sprint, split ordered layers into stacked pull requests, and carry each change through review and merge.
`project guide [route|sprint|stack|ship]` prints these guides from this skill.

## Route

Read [route](./references/route.md) before writing any repository file, committing, pushing or merging, including in a worktree or as a subagent.
Never edit the primary checkout: every change reaches the default branch through a pull request.

## Sprint

Read [sprint](./references/sprint.md) for a multi-part or cross-repo goal: you are the orchestrator, and each part of the sprint goes to its own subagent.

## Stack

Read [stack](./references/stack.md) only when the person asks for separately reviewed, ordered layers, when the person adds to work whose pull request is still open (and is not a sprint part), or when a layer needs restacking.

## Ship

Read [ship](./references/ship.md) when a committed branch is ready to submit, or when checking on, reattaching to, or finishing a pull request, sprint part or stack.
