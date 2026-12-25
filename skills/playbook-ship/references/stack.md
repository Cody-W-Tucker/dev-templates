Stack workflow (one pull request per layer, merged together):

1. Order the layers bottom to top so each layer builds only on the layers below it. Keep every layer small enough to review on its own.
2. Start the bottom layer with `project start <branch>`, or use the harness's own worktree as the route describes, and each higher layer with `project start <branch> --from <layer-below>`.
3. Layers can be built in parallel. To build a layer before the one below it exists, start it with `project start <branch>` and give it its place later with `project stack restack <layer-below>` in its worktree, or with `project ship --base <layer-below>` when you ship it.
4. Give every worker these instructions: stay in your worktree, commit there, never ship, push or merge, run nothing the pipeline runs, and report the diff and what you checked when done.
5. Read each finished layer's diff, then ship bottom to top. Run `project ship` in a layer's worktree once the layer below it is pushed. Ship restacks the layer onto the layer below it and opens its pull request against that layer. When the restack conflicts, resolve it, run `git rebase --continue`, then re-run the same ship command with the same arguments (for example `project ship --base <layer-below> '<intent>'`).
6. When the pipeline changes a lower layer, run `project stack restack` in each layer above it, bottom up, and ship each again.
7. For cross-repo work, record a layer's dependency on an upstream merge with `project stack pending <note>`; ship refuses that layer until `project stack clear`.
8. `project stack` shows the layers below and above the current branch and, when origin is on GitHub, every layer's open pull request bottom to top with its draft state, base and head. It marks a failed GitHub query `PR unknown`, never `no open PR`. `project status` on the top layer prints the command that merges the whole stack.
