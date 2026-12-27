# skills

This directory holds the agent skills the playbook ships. Projects receive them through the locked playbook, and Home Manager installs the same bundle into coding harnesses.

## Skills

| Skill | Invoked by | Purpose |
| --- | --- | --- |
| `playbook-bootstrap` | Operator | Wires the playbook into a project, fits lessons, accounts for comments and tests, and offers integrations. |
| `playbook-update` | Operator | Moves a project to a newer playbook version and fixes what it reports. |
| `playbook-verify` | Operator | Chooses and builds the checks that prove user-facing behavior in a project. |
| `playbook-workarounds` | Model | Declares dated workarounds and resolves expiry and obsolete warnings. |
| `playbook-ship` | Model | Chooses the delivery route for a one-off change, sprint or stack, and ships, monitors, and finishes it. |
| `playbook-report-issue` | Model | Offers to file a playbook bug when the playbook caused friction. |
| `playbook-request-feature` | Model | Offers to send a proven lesson or improvement back upstream. |
| `playbook-invariants` | Model | Names project-only states and rules, then protects each with the smallest type, guard or check. |

Each skill directory has a `SKILL.md` and optional `references/` guides. `submission.md` holds the shared issue submission procedure for the report and feature-request skills. Those two skills follow the GitHub issue templates in `.github/ISSUE_TEMPLATE/`.

`nix/playbook.nix` packages each skill directory. `playbook-skills` links them into `.agents/skills` and `.claude/skills`; integration skills join when their package is in the dev shell. Home Manager installs the same bundle with the No Mistakes skill.

Read [Check and ship a change](../docs/src/ship-changes.md) and [Feed lessons back upstream](../docs/src/feedback-loop.md) for the experience.

## Commands

| Command | Purpose |
| --- | --- |
| `nix run .#playbook-skills` | Link the playbook skills and available integration skills into the current repository. |
| `nix run .#playbook-agents -- show` | Print the shared instructions the skills refer to. |
