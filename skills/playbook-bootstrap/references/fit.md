# Fit

Each playbook lesson is an intent with a mechanism for each kind of work it has met so far.
Fitting installs the version that matches this project, and builds one where none exists.
Fit the mechanism, not the intent: the lesson stays the same, the rule changes shape.

The lessons this playbook version carries are the rules in the `rules` directory of this skill.
Each rule says what it catches, its message says why, and its `metadata` names its lesson.
The project runs them from this version for the languages `checks/playbook.yml` names, and switches any off there with a reason; `playbook-rules status` lists every rule.
A playbook rule is never copied in to change it: the change goes home through `playbook-request-feature`.

## Find what applies

```sh
nix run --inputs-from . playbook#playbook-fit
```

It lists each lesson against the languages in Git, marks each pair covered or open, and prints a reference rule and its tests for each lesson to start from.
A pair is covered only by a rule `playbook-lint` runs here: the baseline `checks/playbook.yml` names, minus what it switches off, plus the project's own rule directories; a playbook rule for a language it does not name, or one it switched off, leaves its pair open.
For each open pair, decide whether the lesson's mechanism is present in that kind of work: does the thing it guards against happen here?
A lesson that cannot happen here is skipped, and the report says why.

## Fill the gaps

Where a lesson applies but no rule covers the language:

- Write the rule for this language from the reference, with the same intent and the reference's message word for word, so every language in the project says the same thing; where the message points at a place, such as where AGENTS.md says the project records decisions, keep the pointer instead of naming the place.
- Write its `valid` and `invalid` cases, including near misses.
- Prove it against this project: it fires on the problem and nowhere else.
- Offer it back through `playbook-request-feature`, so the next project of this kind starts with it.

Write it in `checks/rules/<language>`, with its tests in `checks/tests/<language>`, under an id the playbook does not use.
When sending it back, it belongs beside the lesson's other rules in the playbook's `checks/rules/<language>`, which every project naming that language runs.

## Report

List each lesson with one outcome: covered, filled, or skipped with the reason.
For each gap filled, give the change sent back to the playbook.
