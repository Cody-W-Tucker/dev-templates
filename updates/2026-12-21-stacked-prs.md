# Stacked pull requests replace goal branches

Multi-part work now ships as a stack of small pull requests, one per layer, that merge to the default branch together. Goal branches made one large pull request that was too big to review well.

- `project start <branch> --from <layer-below>` starts a layer on the layer below it. `project stack restack [<layer-below>]` rebases a layer onto the layer below it, or gives it a new place, so layers can be built in parallel and stacked later.
- `project ship` on a layer restacks it onto the pushed layer below it and runs No Mistakes with `--base-branch <layer-below>`, so its pull request shows only that layer's diff. `project ship --base <layer-below> '<intent>'` gives a branch built before the layer below existed its place at ship time; the layer below must already be shipped, and `--base` is refused on reattach.
- `project stack` lists every layer's open pull request, draft state, base and head, bottom to top, when origin is on GitHub. A failed GitHub query marks the layer `PR unknown` instead of reporting no open pull request.
- `project finish <PR> <SHA> [<PR> <SHA>...]` takes every layer, bottom to top, links them as a GitHub stack with `gh stack`, and merges them in one atomic operation, one squashed commit per layer. `project status` in the top layer prints that command.
- `project integrate` and `project goal` are gone. `project goal pending` and `clear` moved to `project stack pending` and `clear`.
- `project guide goal` is now `project guide stack`. The guide text lives in markdown under `skills/playbook-ship/references/`.

## Apply it

1. Before updating the lock, finish any goal in flight: integrate its worker branches with `project integrate` while the old lock still provides it, then ship the goal branch as one pull request.
2. Update the playbook lock.
3. Make sure stacked pull requests are available on the repository. `project finish` reports when GitHub refuses the stack merge, and a single pull request still merges as before.
