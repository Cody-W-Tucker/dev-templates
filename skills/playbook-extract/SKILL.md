---
name: playbook-extract
description: Turn the rules this project's agent instruction files and skills state in prose into deterministic checks, so the agent no longer has to read and follow them, then offer what would help other projects back to the playbook. Never in the session that wrote the prose.
disable-model-invocation: true
---

# Extract

Evaluate writes lessons as prose; Extract takes the prose an agent has to read and follow and turns what can be decided mechanically into a check.
When a project's instructions say "use pnpm, not npm", the agent should never need to read that: a check finds every `npm` and rewrites it to `pnpm`.
Once the check carries a rule, its prose goes.

## Before you start

If this session wrote the prose you are about to extract, tell the person to start a new session and run this skill again there, and stop.

Read every agent instruction file and skill in the project, nested ones included, and run `nix run --inputs-from . playbook#playbook-lessons -- list --dir lessons`.
Read the rules in the project's `checks/rules`, the copies of the playbook's and the project's own, so what you add fits beside them and does not repeat one.
The copies belong to the project: when prose is a narrower or wider case of one, change that rule instead of adding a second.

## Find what can be decided

Go through the prose rule by rule.
A rule is a candidate when a program could tell, from the files alone, whether it was followed: a tool, command, name, pattern or structure that is right or wrong wherever it appears.
Start with lessons marked `proven`, and with prose agents follow by doing the same mechanical thing every time.
A rule that needs judgment, such as a way of speaking, stays prose.

## Build the check

Pick the strongest mechanism the rule allows, in this order:

1. A structure that makes the mistake impossible, such as a type, a schema or a build step.
2. A rule in the project's `checks/rules` with a `fix`, when the right form is certain, as in `npm` to `pnpm`: `playbook-lint --fix` rewrites every case, and the end-of-turn report shows the agent the rewrite to make.
3. A rule in the project's `checks/rules` that reports it, when the fix needs judgment; `playbook-lint`, `playbook-lsp` and the end-of-turn check run every rule there.
4. A step in a verification pipeline, when the rule is about whether the change works, not how it is written.

Write the mechanism without tool, product or project names where the lesson allows, so it applies to work that looks nothing like where it was learned.
Match the cause, not the surface: a rule that bans one phrase is a symptom check; a rule that catches the construction behind the phrase is the lesson.
The message is what the agent reads in the moment, so it says why the usual pattern is wrong here and what to do instead.

## Test it

Add `valid` and `invalid` cases in the project's `checks/tests`, taken from the shape of the real work, including near misses that look like the mistake but are not.
Then `nix flake check` passes, the rule fires on the mistake and nowhere else, its fix produces the right form, and no existing rule's message now contradicts it.
When the change replaces or retires a check, run the old and new over the same code and report what each catches that the other misses; lock it in only when every difference is intended.

## Remove the prose

Delete the prose the check now carries, in the same change.
Where a lesson record covers it, set its status to `extracted` and list the mechanism's files in `mechanism`.
Open the change for review by someone other than this session.

## Send it home

End the run by showing the person what it applied: each check, what prose it replaced, and what it rewrote.
Include every change to a copy of a playbook rule; `playbook-rules status` lists them as `modified`.
Say which of them you think would help every project, and why; with the person's approval, send each through `playbook-request-feature`.
Decide where each belongs first:

- **The playbook itself:** the lesson holds across kinds of work, such as how comments or instructions behave.
- **A template:** the lesson only applies to one kind of project, such as which package manager a Node project uses; it ships in that template as a starting point the project then owns.
