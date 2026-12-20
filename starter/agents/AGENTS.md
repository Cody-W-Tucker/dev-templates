# Playbook instructions

## Checks

- For Nix values, `project eval` passes arguments directly to the pinned `iets eval`. Use `nix eval` if needed.
- Run `playbook-inventory` in the agent shell at the project root to see common tools, Python YAML support and locked inputs. For a listed flake input, find its source with `nix flake metadata --inputs-from . --json NAME | jq -r .path` (replace `NAME` with the input name).

## Decisions

Record a decision the project must keep in `docs/decisions.md`, or where this project's `AGENTS.md` says, one entry per decision with its reason.

## Making changes

If the project uses the playbook manual, the No Mistakes `document` step writes `docs/src/`. Read pages for expected behavior. For a docs request, pass the user's intent through `project ship`; edit pages yourself only when the person explicitly tells you to. Document and Review must run `nix run --inputs-from . playbook#playbook-docs -- rules` for the full writing instructions.

Pick the route before writing any repository file. No explicit direct-to-main authorization means the pull request route, and its worktree is created before the first write.

- **Pull request (default):** `project start <branch>` creates a worktree from the latest default branch. Do every edit and commit there, never in the primary checkout, because `project ship` refuses to run in it. Submit the committed branch with `project ship "<what the person asked for>"`, or `project ship --intent-file <path>` when the intent needs a paragraph: the request in the person's words plus the decisions made along the way. No Mistakes owns the review, the checks and the PR; an expired wait is not a failure, so reattach with `project ship` and no arguments. Bring every `ask-user` finding back to the person and share the PR link at `checks-passed`. `project status` prints the PR's head, the commits the pipeline added, and the finish command for that head. Merge only when they authorize it: `project finish <PR-number> <full reviewed head SHA>` squash-merges that exact head and fast-forwards the primary checkout; then remove the PR's worktree and branch as it says, once they hold nothing the PR lacks, and ask the person if they do.
- **Effort (parallel work):** when a goal breaks into several pieces to be done in parallel, work on one effort branch and run the pipeline once at the end.
  1. Propose the pieces and get the person's approval.
  2. Create one effort branch and worktree with `project start <effort-branch>`.
  3. Start each worker on its own branch and worktree from the effort branch with `project start <worker-branch> --from <effort-branch>`. Give every worker these instructions: stay in your worktree, commit there, never ship, push or merge, run nothing the pipeline runs, and report the diff and what you checked when done.
  4. As each worker finishes, read its diff and merge it locally into the effort branch with `project integrate <worker-branch>`, resolving conflicts and sending follow-ups back to workers. Keep follow-up work for the same goal on the effort branch.
  5. When the effort is done, ask the person whether to send it to the default branch. On yes, run `project ship` once on the effort branch for one pull request and one merge.
  Problems surface at the final run instead of per piece, so reviewing each piece as it integrates matters; size an effort like a sprint goal, because review quality drops on very large diffs.
- **Direct to the default branch:** only when the person says so. Run the project's lint before committing, and do not push; the person runs whatever update or deploy comes next.

## Reporting

- Before you report work done, check each thing the person asked for against evidence you opened in this session.
- Before `project ship`, run nothing the pipeline runs: no formatter, lint, tests or builds. Check by hand only what it cannot see, such as a live service or a host's state.
- For a pull request, report from the pipeline's run: what it ran and what passed.
- Before a summary or a commit, read `git status` and name the files you changed.
- For noisy checks use `project check -- <command> [args...]`. It returns the command's status and reports a private log path. Use `project check --flake <name>` to reuse a local Nix check result. Report success only from a completed check's status and output.
