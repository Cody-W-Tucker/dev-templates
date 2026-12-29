# Check and ship a change

Every change moves from a committed branch through review, live verification, manual updates and lint to a squash-merge of the exact reviewed head. A person can start that run by hand in No Mistakes, while an agent starts the same run through `project ship`.

```mermaid
flowchart TB
  you(["You"])
  agent{{"Your agent"}}
  tree["Committed branch<br/>in a worktree"]
  gate["No Mistakes gate<br/>no-mistakes remote"]
  daemon["No Mistakes daemon<br/>see Wire your coding harnesses"]
  pipe["Pipeline worktree<br/>Review, Test, Document, Lint, Push, PR, CI"]
  pr["Green pull request"]
  prot["GitHub protection<br/>required checks and rules"]
  finish["project finish<br/>squash-merge reviewed head"]
  clean["project remove<br/>worktree and branch"]
  main["Default branch"]
  auto["Shared GitHub workflows<br/>input update and audit"]
  seed["CI workflow<br/>main runs only"]
  cache["Compiled-packages cache<br/>only packages compiled here"]
  g1["GAP: starter caller never seeds<br/>a default-branch cache"]:::gap

  you -->|"commit on a feature branch"| tree
  agent -->|"commit on a feature branch"| tree
  agent -->|"project ship passes the intent"| gate
  you -->|"git push no-mistakes branch, then bare no-mistakes attaches"| gate
  gate -->|"notifies"| daemon
  daemon -->|"runs steps in a disposable worktree"| pipe
  pipe -->|"pauses for your answer on a real choice"| you
  pipe -->|"pushes the branch and opens"| pr
  pr -->|"checks pass, so project status prints the review link"| you
  you -->|"authorizes the merge"| finish
  agent -->|"runs finish only when authorized"| finish
  prot -->|"requires checks on"| pr
  finish -->|"checks protection, then squash-merges into"| main
  finish -->|"prints cleanup command"| clean
  auto -->|"update workflow opens lock-update pull request"| pr
  auto -->|"protection workflow audits rules daily"| prot
  seed -->|"on main, calls Verify to seed"| cache
  cache -->|"pull request Verify restores newest<br/>from its own branch or main"| pr
  classDef gap stroke:#d33,stroke-width:3px,color:#d33
  g1 -.-> cache
  g1 -.-> pr
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Project CLI | Creates worktrees, submits an intent, prints the review link and finish command, merges the reviewed head and removes merged worktrees. | [Project CLI](../../tools/project/) |
| Ship skill | Chooses a single pull request, sprint or stack, then drives submission, waits, reattachment and finish. | [Ship skill](../../skills/playbook-ship/) |
| Pull request gate | PR gate runs on every pull request edit. In this repository, Verify reruns on an edit only when the base branch changes, and a new push cancels its superseded run. The starter caller for adopting projects does not yet do either. Callers are pinned to a commit SHA. | [PR gate](../../.github/workflows/pr-gate.yml) · [Verify workflow](../../.github/workflows/verify.yml) · [PR caller](../../starter/github/pr-workflow.yml) |
| Protection and updates | Protection workflow audits live rules daily; update workflow opens a lock-update pull request. | [Protection workflow](../../.github/workflows/protection.yml) · [Update workflow](../../.github/workflows/update-inputs.yml) · [Update caller](../../starter/github/update-workflow.yml) |
| Verify cache | Verify restores only locally compiled, unsigned packages, dropping signed paths that public caches serve. This repository's CI calls Verify on main to seed it. A pull request restores the newest saved cache from its own branch or main. | [Verify workflow](../../.github/workflows/verify.yml) · [CI workflow](../../.github/workflows/ci.yml) |

## Starting and watching a run

A person can drive a run from No Mistakes's terminal screen, while an agent uses `project ship` on the same branch.

- **What goes in:** committed feature branch; agent supplies intent, hand push leaves No Mistakes to infer it.
- **What comes out:** disposable worktree runs Review, Test, Document, Lint, Push, PR and CI, then opens PR.
- **Who uses it:** a hand start runs `git push no-mistakes <branch>`, then bare `no-mistakes` attaches or opens the wizard; an agent runs `project ship` (calls `no-mistakes axi run`).
- **What it relies on:** daemon, gate initialized once by `no-mistakes init`, runnable pipeline agent; without the remote, both ship commands stop early naming that command in the primary copy, and the doctor notes it.
- **What you can change:** route and intent text; an expired wait reattaches with `project ship`.

## Pauses, merge and cleanup

Review pauses only for a real choice; a green pull request means checks passed, not that anything merged.

- **What comes out:** at checks-passed `project status` prints review link and `project finish` command with PR and exact head.
- **Who uses it:** you or authorized agent runs finish; a branch behind default rebases and revalidates when the project sets `ci.rebase_behind`.
- **What it relies on:** live protection and checks on exact head; a changed branch refuses merge until reviewed.
- **What you can change:** solo or team protection and exceptions in `checks/protection.yml`.
- After merge, `project finish` prints `project remove` for leftover worktrees and refuses while they hold anything the merge lacks.

## Verify cache

Verify keeps only what this repository compiled, so a later run skips recompiling those packages while public caches serve the signed ones.

- **What goes in:** unsigned paths added during a run, saved only when a missing one is worth restoring.
- **What comes out:** a small saved cache that a pull request restores from its own branch or from main.
- **Who uses it:** Verify in this repository and on pull requests; the starter caller does not seed main, as the gap below records.
- **What it relies on:** GitHub's branch-scoped caches, so a run with no saved cache compiles everything locally.

## What runs without you

Three optional GitHub pieces work around the pipeline. The PR gate checks every pull request, the protection audit runs daily, and the weekly input update opens a draft pull request when its check fails or a ready one when it passes. All three are one-time opt-ins, and a workflow change in a dated update note asks for the caller to be re-pinned. Main and tag runs are never cancelled.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| The starter caller runs Verify only on pull requests, never on the default branch. | Each new pull request in an adopting project restores no default-branch cache and compiles everything locally. | Add a default-branch caller for Verify to the starter, as this repository's CI workflow does. |
