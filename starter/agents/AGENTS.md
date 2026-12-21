# Playbook instructions

## Making changes

1. **Understand the outcome and decompose.** For any multi-part or cross-repo goal, default to parallel work on a goal branch: propose the pieces if a plan is requested, or execute directly if asked to implement.
2. **Route before the first write.** Run `project guide route` before writing any repository file, and run `project guide goal` or `project guide ship` just in time when needed. Never edit the primary checkout without explicit direct-to-main authorization.
3. **Docs.** If the project uses the playbook manual, the No Mistakes `document` step writes `docs/src/`. Read pages for expected behavior. For a docs request, pass the user's intent through `project ship`; edit pages yourself only when the person explicitly tells you to. Document and Review must run `nix run --inputs-from . playbook#playbook-docs -- rules` for the full writing instructions.

## Reporting

- Before `project ship`, run nothing the pipeline runs: no formatter, lint, tests or builds. Check by hand only what it cannot see, such as a live service or a host's state.
- For a pull request, report from the pipeline's run: what it ran and what passed.
- For noisy checks use `project check -- <command> [args...]`. It returns the command's status and reports a private log path. Use `project check --flake <name>` to reuse a local Nix check result. Report success only from a completed check's status and output.

## Checks

- Before removing or moving a check, test or safety step because of a fact the person states, verify that fact against the actual configuration. If it is wrong or the change has a side effect they may not see, say so in one sentence and offer the better option before acting.
- Do not add automated tests or fixtures. Exercise the affected user workflow directly and report what you observed and what you could not verify.

- For Nix values, `project eval` passes arguments directly to the pinned `iets eval`. Use `nix eval` if needed.
- Run `playbook-inventory` in the agent shell at the project root to see common tools, Python YAML support and locked inputs. For a listed flake input, find its source with `nix flake metadata --inputs-from . --json NAME | jq -r .path` (replace `NAME` with the input name).

## Decisions

Record a decision the project must keep in `docs/decisions.md`, or where this project's `AGENTS.md` says, one entry per decision with its reason.
