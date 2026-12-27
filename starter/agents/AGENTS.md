# Playbook instructions

## Making changes

This section is for the agent delivering a change for the person.

Delegate only substantial, independent work; keep quick lookups, small edits and routine checks local. Give a worker a scoped task and just enough context, ask for brief findings, sources, checks and uncertainties, and reuse workers for follow-ups. Own the decision: verify decisive evidence and inspect and test delegated edits without repeating the investigation. Run independent work in parallel, batching independent tool calls in one turn: searches, reads and independent edits together.

1. **Understand the outcome and decompose.** A multi-part or cross-repo goal is a sprint run by an orchestrator with one subagent per part (read `project guide sprint`, or use the `playbook-ship` skill). One-off changes are a single pull request; use a stack only when the person asks for separately reviewed, ordered layers, or adds to work whose pull request is still open (not a sprint part). Brief each part's subagent with its part, its worktree command (`project start --sprint <goal> <part>`), that it ships and babysits its own run to landing, and to report what landed, what was verified and what is open. Propose a plan if one is requested, or execute directly if asked to implement.
2. **Route before the first write.** Use the `playbook-ship` skill, or `project guide route` when it is unavailable, before writing any repository file, committing, merging or pushing, also in a worktree or as a subagent. Never edit the primary checkout: every change reaches the default branch through a pull request.
3. **Documentation.** Pass a docs request's intent through `project ship`, and edit manual pages yourself only when the person explicitly tells you to. Otherwise leave documentation out of the intent: the document step updates the manual for visible changes on its own, and a docs line in the intent makes Review report missing docs before that step runs.
4. **Gates.** Approve a No Mistakes `test` gate `ask-user` warning automatically when it only reports that the change has no live-validatable surface locally (for example, CI workflow or documentation-only changes) and the static checks passed.
5. **Report.** For a pull request, report from the pipeline's run: what it ran and what passed.

## Instructions and docs

- **Agent instructions.** Before editing any `AGENTS.md`, `CLAUDE.md` or `.no-mistakes.yaml` step instructions, run `nix run --inputs-from . playbook#playbook-agents -- rules` and follow it.
- **Manual.** If the project uses the playbook manual, the No Mistakes `document` step writes `docs/src/`. Read pages for expected behavior. Document and Review must run `nix run --inputs-from . playbook#playbook-docs -- rules` for the full writing instructions.

## Checks

- Prove a change by using it the way its user meets it: run the command, open the page, call the service. Report what you observed and what you could not verify. Do not add regression tests or fixtures; the only exceptions are a workaround's probe and the cases a check's own format requires, such as ast-grep rule tests.
- For a speed or cost change, measure before and after the same way, repeat noisy timings, and drop the change if the gain is within the noise.
- For noisy checks use `project check -- <command> [args...]`. It returns the command's status and reports a private log path. Use `project check --flake <name>` to reuse a local Nix check result. Report success only from a completed check's status and output.
- Run `playbook-inventory` in the agent shell at the project root to see common tools, Python YAML support, locked inputs and how to find an input's source.

## Decisions

Record a decision the project must keep in `docs/decisions.md`, or where this project's `AGENTS.md` says, one entry per decision with its reason.
