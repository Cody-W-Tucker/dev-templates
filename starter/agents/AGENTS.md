# Playbook instructions

## Making changes

This section is for the agent delivering a change for the person. A No Mistakes pipeline step skips it: it works in the run's worktree under its step instructions and never starts, ships or merges a change.

1. **Understand the outcome and decompose.** For any multi-part or cross-repo goal, default to a stack of small pull requests that merge together: propose the ordered layers if a plan is requested, or execute directly if asked to implement.
2. **Route before the first write.** Use the `playbook-ship` skill before writing any repository file, committing, merging or pushing, also in a worktree or as a subagent, with `project guide route` as the fallback when it is unavailable (`project guide ship` before merging), and for stack and ship guidance just in time. Never edit the primary checkout: every change reaches the default branch through a pull request.
3. **Leave the pipeline's work to the pipeline.** Before `project ship`, run nothing the pipeline runs: no formatter, lint, tests or builds. Check by hand only what it cannot see, such as a live service or a host's state.
4. **Documentation.** Pass a docs request's intent through `project ship`, and edit manual pages yourself only when the person explicitly tells you to. Otherwise leave documentation out of the intent: the document step updates the manual for visible changes on its own, and a docs line in the intent makes Review report missing docs before that step runs.
5. **Gates.** Approve a No Mistakes `test` gate `ask-user` warning automatically when it only reports that the change has no live-validatable surface locally (for example, CI workflow or documentation-only changes) and the static checks passed.
6. **Report.** For a pull request, report from the pipeline's run: what it ran and what passed.

## Instructions and docs

- **Agent instructions.** Before editing any `AGENTS.md`, `CLAUDE.md` or `.no-mistakes.yaml` step instructions, run `nix run --inputs-from . playbook#playbook-agents -- rules` and follow it.
- **Manual.** If the project uses the playbook manual, the No Mistakes `document` step writes `docs/src/`. Read pages for expected behavior. Document and Review must run `nix run --inputs-from . playbook#playbook-docs -- rules` for the full writing instructions.

## Checks

- Do not add automated tests or fixtures. Exercise the affected user workflow directly and report what you observed and what you could not verify.
- For noisy checks use `project check -- <command> [args...]`. It returns the command's status and reports a private log path. Use `project check --flake <name>` to reuse a local Nix check result. Report success only from a completed check's status and output.
- For Nix values, `project eval` passes arguments directly to the pinned `iets eval`. Use `nix eval` if needed.
- Run `playbook-inventory` in the agent shell at the project root to see common tools, Python YAML support and locked inputs. For a listed flake input, find its source with `nix flake metadata --inputs-from . --json NAME | jq -r .path` (replace `NAME` with the input name).

## Decisions

Record a decision the project must keep in `docs/decisions.md`, or where this project's `AGENTS.md` says, one entry per decision with its reason.
