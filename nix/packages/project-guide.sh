project_guide() {
  if [ "$#" -eq 0 ]; then
    cat <<'EOF'
Usage: project guide <topic>

Topics:
  route  Choose between pull request, goal, or direct-to-default-branch
  goal   Run parallel worker branches on a shared goal branch
  ship   Submit, monitor, and finish a pull request
EOF
    return 0
  fi
  [ "$#" -eq 1 ] || project_error "$(project_usage guide)"
  case "$1" in
    route)
      cat <<'EOF'
Pick the route before writing any repository file. Never edit the primary checkout without explicit direct-to-main authorization.

- Pull request (single change): run `project start <branch>` to create a worktree from the latest default branch. Do every edit and commit there, then run `project guide ship`.
- Goal (default for multi-part or cross-repo work): work in parallel on one goal branch, integrate worker branches locally, and ship once. Run `project guide goal`.
- Direct to default branch (only when explicitly authorized): run the project's lint before committing, and do not push; the person runs whatever update or deploy comes next.
EOF
      ;;
    goal)
      cat <<'EOF'
Goal workflow (parallel work on one goal branch):

1. Create one goal branch and worktree: `project start <goal-branch>`.
2. Start each worker from the goal branch: `project start <worker-branch> --from <goal-branch>`.
3. Give every worker these instructions: stay in your worktree, commit there, never ship, push or merge, run nothing the pipeline runs, and report the diff and what you checked when done.
4. As each worker finishes, read its diff and merge it locally into the goal branch with `project integrate <worker-branch>`, resolving conflicts and sending follow-ups back to workers. Keep follow-up work for the same goal on the goal branch.
5. For cross-repo goals, keep dependent pin updates on the same goal branch until upstream merges.
6. When the goal is done, run `project ship` once on the goal branch for one pull request and one merge (see `project guide ship`).

Problems surface at the final run instead of per piece, so reviewing each piece as it integrates matters. Size a goal like a sprint goal, because review quality drops on very large diffs.
EOF
      ;;
    ship)
      cat <<'EOF'
Ship workflow:

1. Submit the committed branch with `project ship "<what the person asked for>"`, or `project ship --intent-file <path>` when the intent needs a paragraph (the request in the person's words plus decisions made along the way).
2. No Mistakes owns the review, checks, and PR. An expired wait is not a failure: reattach with `project ship` and no arguments.
3. Bring every `ask-user` finding back to the person and share the PR link at `checks-passed`.
4. Check state with `project status` (PR head, pipeline commits, finish command) or `project status --all` (worktrees, starter, integration, open PRs, check progress).
5. Merge only when authorized: run `project finish <PR-number> <full reviewed head SHA>` to squash-merge that exact head and fast-forward the primary checkout, then remove the PR's worktree and branch with the `wt remove` command `project finish` prints, once they hold nothing the PR lacks (ask the person if they do).
EOF
      ;;
    *)
      project_error "Unknown guide topic: $1 (available: route, goal, ship)"
      ;;
  esac
}
