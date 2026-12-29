# Feed lessons back upstream

Playbook improves across its adopting projects by turning real friction into shared rules, skills and lessons. Agents notice the friction and draft a public issue, but nothing leaves the machine until the person approves it.

```mermaid
flowchart TB
  you(["You"]) -->|"work with"| agent{{"Working agent"}}
  agent -->|"meets friction in"| playbook["Playbook check, skill or wiring"]
  playbook -->|"wrong result or missing capability"| friction["Friction or proven lesson"]
  friction -->|"offer to draft once"| skill["Report or request skill"]
  skill -->|"draft shown for approval"| you
  you -->|"approve exact text"| issue["Public GitHub issue"]
  issue -->|"becomes or updates"| lessons["checks/lessons record"]
  lessons -->|"justifies"| rules["Shared rule, skill or template"]
  rules -->|"guidance lint checks examples, conflicts and stale references"| guidance["Ratchet in playbook-lint"]
  guidance -->|"gates changes to"| playbook
  playbook -->|"ships through a lock update"| lock["New playbook lock"]
  lock -->|"updates rules and tools in"| projects["Adopting projects"]
  rules -->|"carries metadata lesson id"| lessons
  rules -->|"weakening without a stated reason flagged by"| review["Pipeline review<br/>compares changed rules and cases with base"]
  review -->|"asks you about"| you
  g1["GAP: rule metadata can name a lesson with no record"]:::gap
  rules -.- g1 -.- lessons
  classDef gap stroke:#d33,stroke-width:3px,color:#d33
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Issue and feature skills | Model-invocable skills offer to draft a public issue when the playbook caused friction or a proven lesson would help others; nothing sends without exact approval. | [Report skill](../../skills/playbook-report-issue/) · [Feature skill](../../skills/playbook-request-feature/) · [Submission steps](../../skills/submission.md) |
| Issue templates | Public bug-report and feature-request forms; each skill links its matching template and its submission steps. | [Issue templates](../../.github/ISSUE_TEMPLATE/) |
| Lesson records | Each lesson records when it applies, what goes wrong, what to do, origin, retire condition, signals and mechanisms. | [Lessons registry](../../checks/lessons/) |
| Lessons CLI | Lists and validates lesson records and the mechanism paths listed in each record. | [Lessons CLI](../../tools/playbook-lessons/) |
| Guidance lint | Ratchet typechecks rule blocks and examples, and reports conflicts, unchecked claims and stale references during `playbook-lint`. | [Ratchet](../../vendor/ratchet/) · [Lint runner](../../tools/playbook-lint/) |
| Shared rules and tests | Each shared rule names its lesson in metadata and carries valid and invalid cases; projects run the rules through `playbook-lint`, and this repository runs their tests. Pipeline review asks when a rule or case was weakened without a stated reason. | [Shared rules](../../checks/rules/) · [Rule tests](../../checks/tests/) |

## From friction to an issue

The agent doing the work notices friction, but the issue waits for the person's yes.

- **What goes in:** check on valid code, misleading message, broken wiring, proven lesson or shared rule needing change.
- **What comes out:** filled template draft naming locked revision; after approval `gh` creates it; without `gh` you get draft and repo.
- **Who uses it:** agent offers at turn end; you approve exact title and body; maintainers receive it.
- **What it relies on:** flake lock or commit for version, public issue without private names, `gh` auth.
- **What you can change:** template sections and submission steps; nothing sends without your agreement.

## Lessons and guidance checks

A rule stays only while a recorded lesson and a passing guidance check defend it.

- **What goes in:** rule metadata, lesson record with status, form and mechanisms, guidance files.
- **What comes out:** `playbook-lessons` validates records and paths; the rules check requires a lesson id and rejects playbook stamps; `playbook-fit` groups by lesson; layers ends with settled lessons; Ratchet checks examples, conflicts and stale references.
- **Who uses it:** rule authors and reviewers; adopting projects see it through `playbook-lint` and locked skills. Pipeline review guards weakened rules only where the seeded review instructions landed; existing projects merge them by hand from a dated update note.
- **What it relies on:** `checks/lessons/`, `checks/rules/`, and `playbook-lint` in the pipeline.
- **What you can change:** status, origin, retire condition and signals.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| Nothing checks that a rule's `metadata.lesson` names a lesson record, or that the record lists the rule. | A typo or deleted record passes both checks; `playbook-fit` still treats the rule as a lesson, with no recorded origin or retire condition. | Have the lessons check read shared rules and fail when a rule names a missing lesson or the lesson's `mechanism` omits that rule. |
