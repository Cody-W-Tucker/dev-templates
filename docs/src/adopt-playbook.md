# Adopt and update the playbook

Adoption moves an existing repository onto the playbook baseline once. After that, moving the lock brings changed rules, shared instructions and tools together, while the project keeps only its choices in `checks/playbook.yml`.

```mermaid
flowchart LR
  you(["You"]) -->|"starts adoption or upgrade"| boot["Bootstrap<br/>wire, fit, comments, tests, integrations"]
  boot -->|"checks each piece with"| doctor["Doctor"]
  doctor -->|"lists fixes, gaps and offers"| boot
  boot -->|"writes wiring into"| project["Your project<br/>flake, agent file, pipeline"]
  boot -->|"records languages in"| baseline["checks/playbook.yml"]
  baseline -->|"loads locked rules into"| rules["Shared rules<br/>from locked playbook"]
  rules -->|"gate edits and pull requests in"| project
  project -->|"moves lock with flake update"| update["Update skill"]
  update -->|"reconciles off rules and new findings"| boot
  project -->|"opens pull request"| review["Pipeline review"]
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Bootstrap | Five ordered steps wire the flake, fit lessons, account for comments and tests, and offer integrations. | [Bootstrap skill](../../skills/playbook-bootstrap/) |
| Doctor and fit | Doctor reports wiring lines; fit matches lessons to the project's languages and prints reference rules. | [Doctor](../../tools/playbook-doctor/) · [Fit](../../tools/playbook-fit/) |
| Baseline declaration | `checks/playbook.yml` names the languages and records each switched-off rule with a reason. | [Rule manager](../../tools/playbook-rules/) |
| Shared rules and instructions | Rules, shared instructions and tools run from the locked playbook; project rules live in `checks/rules/`. | [Shared rules](../../checks/rules/) · [Agent instructions](../../starter/agents/) |
| Upgrade | Moving the `playbook` lock delivers changes; the update skill reconciles off rules and new findings. | [Update skill](../../skills/playbook-update/) |
| Comments and tests | Bootstrap accounts for each existing comment and test, keeping lasting reasons in decisions or workaround probes. | [Comment ledger](../../tools/playbook-comments/) |

## Bootstrap

Adoption runs in five steps so each step rests on checks and comments already accounted for.

- **What goes in:** a Git repository, its flake, agent instructions and pipeline config.
- **What comes out:** wired checks and dev shell, `checks/playbook.yml`, a comment ledger, a test ledger and accepted integrations.
- **Who uses it:** an operator-invoked skill; the doctor drives each fix until the project passes.
- **What it relies on:** a clean Git tree and, for live protection, GitHub reach.
- **What you can change:** the flake input must be named `playbook`; a project that carries no input runs the newest published version instead.

## Baseline and upgrades

Only the project's choices live in the repository; everything else runs from the locked playbook.

- **What goes in:** declared languages, off rules, a newer lock and dated update notes.
- **What comes out:** rule rows such as off-behind, off-retired, copy and missing; notes tell the update skill when callers need re-pinning or pipeline instructions need merging by hand.
- **Who uses it:** `playbook-lint`, the language server, turn check and comment ledger load the same baseline.
- **What it relies on:** the `playbook` input name and `checks/playbook.yml`; callers pin a commit SHA separately.
- **What you can change:** switch a rule off with a reason, turn one on, add a language or migrate copies. Review questions the reason only where the pipeline carries the manual's instructions.
