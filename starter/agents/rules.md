# Writing agent instructions

These rules apply to every `AGENTS.md`, `CLAUDE.md` and harness-wide instruction file. Every line in them is read on every turn, so every line has to earn its place.

## Two readers

- Two kinds of agent read the same file: one delivering a change for the person, and a No Mistakes pipeline step reviewing, testing, fixing or documenting a run in the pipeline's own worktree.
- Write each line so it is correct for both, except delivery guidance, which belongs under `## Making changes` in the shared instructions: `playbook-agents show` leaves that section out for pipeline steps, so every other section must hold for both. Before keeping a line, ask whether it would mislead a pipeline step working on this change.
- Do not put delivery in a project's own `AGENTS.md`: worktree creation, `project start`, `project ship`, `project finish`, merge authorization and what to run before shipping belong to the `playbook-ship` skill and the shared instructions. Where a project needs a delivery override, write it as a condition the pipeline step can tell does not apply ("When you start a change for the person: ...").
- Point pipeline step instructions in `.no-mistakes.yaml` at a skill or a command by name, never at a section of an `AGENTS.md`, so editing this file cannot break a step.

## What belongs

Write only what an agent cannot find by reading the repository, or would have to rediscover every session:

- Constraints that never show in the code: who runs what, what the agent cannot or must not touch, where a value is decided.
- Places the code misleads: a pattern that is everywhere but must not be copied, a directory that looks dead but is not.
- Workflows that live outside the repository: how secrets reach it, what a person does after a merge.
- A correction the person has had to give twice.

Prefer a constraint ("do not X") over a directive ("follow the style"). Say what the agent cannot do as a fact, and name the one action that would still do harm.

## What does not belong

- **Overviews.** Directory listings and summaries of what the project is; the agent reads the code. One sentence that says where to start is enough.
- **What a check already enforces.** Formatting, naming and lint rules, and descriptions of what turn-check, a language server or the pipeline does. Say how to act on their report, not what they check.
- **Procedures.** Anything with steps or that only some tasks need becomes a skill, loaded when it applies.
- **Rules that must never bend.** Make them a ratchet rule or a harness hook; prose is a guideline the agent may judge does not apply.
- **Copies of the shared instructions.** `playbook-agents show` prints them from the locked version; repeating them lets the two drift and contradict.
- **Retired tools and history.** Record a decision in the place the project keeps decisions, not here.

## Shape

- Keep the root file short; `playbook-doctor` notes one over 8192 bytes, paragraphs copied from the shared instructions or a skill, delivery lines outside a "When you start a change for the person:" paragraph, and a `.no-mistakes.yaml` step whose instructions pass 2048 bytes.
- A folder `AGENTS.md` holds only what an agent editing that folder needs: conventions, invariants, verification and gotchas.
- When a line points at another file, say when to read it and why, or the agent ignores it.
- Resolve contradictions by deleting one side; never leave two rules for the agent to pick between. `playbook-agents layers [PATH]` prints every layer an agent reads there, with the playbook's lessons.
- Plain wording. Emphasis and capitals do not make a rule stick; a shorter file or a check does.
