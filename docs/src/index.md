# Tools enforce standards so agents focus on work

Every rule written in prose costs agent attention on every session and still drifts over time.

Playbook replaces piled-up advice with deterministic checks, starter Nix flake templates and a pull-request pipeline that every project receives through one `flake.lock` update.

## The loop

You start a project from a template or adopt the playbook in an existing repository. While your agent works, editor diagnostics, command guards and end-of-turn checks catch mistakes in the moment. When the work is ready, No Mistakes reviews, tests, updates the manual and lints the branch in an isolated worktree. When merging is authorized, you or an authorized agent squash-merge the exact reviewed head. Recurring lessons graduate back into the locked playbook so every project improves together.

```mermaid
flowchart LR
    work["<b>Work</b><br/>Agent edits in a worktree<br/>Editor + command + turn guards"]
    gate["<b>No Mistakes</b><br/>Review -> Test -> Document -> Lint"]
    human["<b>Authorized merge</b><br/>Exact reviewed head<br/>by you or your agent"]
    lock["<b>Locked Playbook</b><br/>One flake.lock update<br/>ships improvements everywhere"]
    work --> gate --> human --> lock
    lock -. "Rules, skills & tools" .-> work
```

## How it works

| Rule | Here |
| --- | --- |
| Tools over prose | Agents work freely and hear from a check only when code breaks a rule. |
| One lock delivers everything | Moving the `playbook` input updates starter rules, shared agent instructions and tools together. |
| No local forks of shared rules | A project adds domain rules beside the baseline, never copies or shadows playbook rules. |
| Real scenarios over redundant tests | Agents drive the affected user workflow directly instead of accumulating mock-heavy test suites. |
| The pipeline verifies every change | The agent that writes a change never verifies it; merging the exact reviewed head needs your authorization. |

Read the manual by what you are doing:

- **Getting started:** [templates](start-template.md), [adoption and updates](adopt-playbook.md), [coding harnesses](harness-feedback.md).
- **Day-to-day workflow:** [checking and shipping](ship-changes.md), [verifying user workflows](verify-changes.md), [workarounds and roots](workarounds-and-roots.md), [manuals](add-manual.md).
- **Growing the system:** [optional integrations](integrations.md), [feeding lessons upstream](feedback-loop.md).
