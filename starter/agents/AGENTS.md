# Playbook instructions

## Checks

- For Nix values, `project eval` passes arguments directly to the pinned `iets eval`. Use `nix eval` if needed.
- Run `playbook-inventory` in the agent shell at the project root to see common tools, Python YAML support and locked inputs. For a listed flake input, find its source with `nix flake metadata --inputs-from . --json NAME | jq -r .path` (replace `NAME` with the input name).
- `playbook-lint` runs the playbook's checks for the languages `checks/playbook.yml` names, plus this project's own rules in `checks/rules` and their tests in `checks/tests`.
  The language server shows them while you edit, and the No Mistakes lint runs them before a change merges; when one reports something, follow its message instead of working around it.
- The playbook's rules run from the playbook itself, so nothing of them is copied here and a copy is refused.
  Switch one off with `nix run --inputs-from . playbook#playbook-rules -- off <id> <reason>` only when the person agrees; `status` in place of `off` lists every rule.
  When a rule is wrong for every project, offer the change through `playbook-request-feature`.
- `ast-grep-ignore` is refused in any file a rule checks; change the code so the check passes.

## Decisions

Code carries no comments.
Record a decision the project must keep in `docs/decisions.md`, or where this project's `AGENTS.md` says, one entry per decision with its reason.

## Making changes

If the project uses the playbook manual, the No Mistakes `document` step writes `docs/src/`. Read pages for expected behavior. For a docs request, pass the user's intent through `project ship`; edit pages yourself only when the person explicitly tells you to. Document and Review must run `nix run --inputs-from . playbook#playbook-docs -- rules` for the full writing instructions.

Pick the route before writing any repository file. No explicit direct-to-main authorization means the pull request route, and its worktree is created before the first write.

- **Pull request (default):** `project start <branch>` creates a worktree from the latest default branch. Do every edit and commit there, never in the primary checkout, because `project ship` refuses to run in it. Submit the committed branch with `project ship "<what the person asked for>"`, or `project ship --intent-file <path>` when the intent needs a paragraph: the request in the person's words plus the decisions made along the way. No Mistakes owns the review, the checks and the PR; an expired wait is not a failure, so reattach with `project ship` and no arguments. Bring every `ask-user` finding back to the person and share the PR link at `checks-passed`. `project status` prints the PR's head, the commits the pipeline added, and the finish command for that head. Merge only when they authorize it: `project finish <PR-number> <full reviewed head SHA>` squash-merges that exact head and fast-forwards the primary checkout; then remove the PR's worktree and branch as it says, once they hold nothing the PR lacks, and ask the person if they do.
- **Direct to the default branch:** only when the person says so. Run the project's lint before committing, and do not push; the person runs whatever update or deploy comes next.

## Reporting

- Before you report work done, check each thing the person asked for against evidence you opened in this session.
- Before a summary or a commit, read `git status` and name the files you changed.
- For noisy checks use `project check -- <command> [args...]`. It returns the command's status and reports a private log path. Use `project check --flake <name>` to reuse a local Nix check result. Report success only from a completed check's status and output.
