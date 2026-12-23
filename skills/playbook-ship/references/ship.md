Ship workflow:

1. Submit the committed branch with `project ship "<what the person asked for>"`, or `project ship --intent-file <path>` when the intent needs a paragraph (the request in the person's words plus decisions made along the way). In a stack, each layer ships with the intent for that layer.
2. No Mistakes owns the review, checks, and PR. An expired wait is not a failure: reattach with `project ship` and no arguments.
3. Bring every `ask-user` finding back to the person, except a `test` gate warning that only reports no live-validatable surface locally when static checks passed, and share the PR link at `checks-passed`. For a stack, share every layer's PR link.
4. Check state with `project status` (PR head, stack layers, pipeline commits, finish command) or `project status --all` (worktrees, stack, starter, integration, open PRs, check progress).
5. Merge only when authorized: run the `project finish` command that `project status` prints. For one PR it is `project finish <PR-number> <full reviewed head SHA>`. For a stack it lists every layer's PR number and reviewed head SHA, bottom to top, and merges them together, one squashed commit per layer. It fast-forwards the primary checkout, then prints the `wt remove` command for each worktree and branch. Run them once they hold nothing the PRs lack (ask the person if they do).
