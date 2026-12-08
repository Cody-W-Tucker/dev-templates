# project status, and finish cleans up after the merge

`project status [PR]` prints a pull request's head SHA, the commits on it that the local branch lacks, such as the ones No Mistakes pushed, and the `project finish` command for that head, so nobody looks the SHA up by hand.
`project finish` now also deletes the local branch it removes the worktree for, under the same proof that the merged head contains it, and fast-forwards the primary checkout when it is on the default branch; it says why when it leaves either alone.
`project ship` brings in the commits No Mistakes pushed to the branch and puts new local commits on top of them, and syncs the working copy after each run, so nobody runs `no-mistakes axi sync` by hand; it stops, changing nothing, only when the two conflict.

## Apply it

1. Update the playbook input so the installed `project` command has `status`.
2. If the project kept the seeded `## Making changes` section in `AGENTS.md`, take the new last sentence of its pull request bullet from `starter/agents/AGENTS.md`, which names `project status` and what `finish` now cleans up.
3. Delete local branches left behind by earlier squash merges, after checking each one's pull request is merged: `gh pr list --state merged --head <branch>`, then `git branch -D <branch>`.
