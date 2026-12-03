# Fit

Each playbook lesson is an intent with a mechanism for each kind of work it has met so far.
Fitting installs the version that matches this project, and builds one where none exists.
Fit the mechanism, not the intent: the lesson stays the same, the rule changes shape.

The lessons this playbook version carries are the rules in the `rules` directory of this skill.
Each rule says what it catches, its message says why, and its `metadata` says where it came from and when it stops applying.

## Find what applies

```sh
nix run --inputs-from . playbook#playbook-fit
```

It lists each lesson against the languages in Git, marks each pair covered or open, and prints a reference rule and its tests for each lesson to start from.
For each open pair, decide whether the lesson's mechanism is present in that kind of work: does the thing it guards against happen here?
A lesson that cannot happen here is skipped, and the report says why.

## Fill the gaps

Where a lesson applies but no rule covers the language:

- Write the rule for this language from the reference, with the same intent and message.
- Write its `valid` and `invalid` cases, including near misses.
- Prove it against this project: it fires on the problem and nowhere else.
- Offer it back through `playbook-request-feature`, so the next project of this kind starts with it.

Until the playbook ships it, the project carries the rule in its own `checks/rules`, with its tests in `checks/tests`; `playbook-lint`, `playbook-lsp` and the end-of-turn hook pick it up beside the playbook's rules.
When sending it back, a rule for one language belongs in that language's template, not in the playbook itself.

## Report

List each lesson with one outcome: covered, filled, or skipped with the reason.
For each gap filled, give the change sent back to the playbook.
