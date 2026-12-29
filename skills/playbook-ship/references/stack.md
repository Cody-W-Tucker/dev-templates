Stack workflow (one pull request per layer, merged together). Keep going from layer to layer: do not ask whether to stack a part, and do not wait for a merge between layers.

1. Order the layers bottom to top so each layer builds only on the layers below it. Keep every layer small enough to review on its own.
2. Start the bottom layer with `project start <branch>`, or use the harness's own worktree as the route describes, and each higher layer with `project start <branch> --from <layer-below>`.
3. Layers can be built in parallel. To build a layer before the one below it exists, start it with `project start <branch>` and give it its place later with `project stack restack <layer-below>` in its worktree, or with `project ship --base <layer-below>` when you ship it.
4. For a stack layer (not a sprint part), give its worker these instructions: stay in your worktree, commit there, never ship, push or merge, run no tests or builds the pipeline runs, and report the diff and what you checked when done.
5. Read each finished layer's diff, then ship bottom to top. Run `project ship` in a layer's worktree once the layer below it is pushed. Ship restacks the layer onto the layer below it and opens its pull request against that layer. When the restack conflicts, resolve it, run `git rebase --continue`, then re-run the same ship command with the same arguments (for example `project ship --base <layer-below> '<intent>'`).
6. When the pipeline changes a lower layer, run `project stack restack` in each layer above it, bottom up, and ship each again.
7. For cross-repo work, record a layer's dependency on an upstream merge with `project stack pending <note>`; ship refuses that layer until `project stack clear`.
8. `project stack` shows the layers below and above the current branch and, when origin is on GitHub, every layer's open pull request bottom to top with its draft state, base and head. It marks a failed GitHub query `PR unknown`, never `no open PR`. `project status` on the top layer prints the command that merges the whole stack.

`project` prints the next step from these lines, filling in the names:

- `start`: {layer} is now a layer on {below}. Stack: {stack}. Layers merge together at the end, not one at a time. Ship each layer once the one below it is pushed; do not wait for a merge. If {layer} does not need {below}'s changes, start it without --from.
- `passed`: {layer} passed. Do not merge it yet: it merges with the layers above it. Next: ship {next} from {worktree}.
- `passed-below`: {layer} passed. Do not merge it yet: it merges with the layers above it, which are all shipped. Next: once {top} passes, run project status in {worktree} for the command that merges the whole stack.
- `changed`: {layer} passed, but the layers above it were built on an older version. Do not merge it yet. Next: restack and ship again, bottom up: {above}.
- `top-passed`: {layer} passed and is the top layer. Once every layer below it has passed too, ask the person once to approve the whole stack, then run the project finish command above.
- `finish-unshipped`: Nothing was merged: PR #{number} merges together with the layers above it: {above}. Next: ship {next} from {worktree}.
- `finish-lower`: Nothing was merged: PR #{number} merges together with the layers above it: {above}. Next: run project status in {worktree} for the command that merges the whole stack.
- `finish-elsewhere`: Nothing was merged: PR #{number} merges together with the layers above it, starting with PR #{child}. Next: run project status {child}, and follow it up to the top layer.
