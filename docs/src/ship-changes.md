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
  seed["Verify callers on<br/>default branch"]
  cache["Compiled-packages caches<br/>one per job, only packages compiled there"]
  cijobs["CI check and build jobs<br/>this repository only"]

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
  seed -->|"this repo CI and starter caller call<br/>Verify on the default branch to seed"| cache
  cache -->|"pull request Verify restores newest<br/>from its own branch or the default branch"| pr
  cijobs -->|"each restores and saves<br/>its own named cache"| cache
  cache -->|"check and build skip recompiling<br/>packages they compiled before"| cijobs
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Project CLI | Creates worktrees, submits an intent, prints the review link, finish command and next stack step, merges the reviewed head, serializes worktree preparation, removes merged worktrees, and checks live protection with required checks passed on given heads without merging. | [Project CLI](../../tools/project/) |
| Ship skill | Chooses a single pull request, sprint or stack, then drives submission, waits, reattachment and finish. | [Ship skill](../../skills/playbook-ship/) |
| Pull request gate | PR gate runs on every pull request edit. The generated starter caller runs Verify on title-or-description-only edits too, and a new push cancels its superseded run. This repository's separate edited-PR workflow still skips those edits. Callers are pinned to a commit SHA. | [PR gate](../../.github/workflows/pr-gate.yml) · [Verify workflow](../../.github/workflows/verify.yml) · [PR caller](../../starter/github/pr-workflow.yml) |
| Protection and updates | Protection workflow audits live rules daily; update workflow opens a lock-update pull request. | [Protection workflow](../../.github/workflows/protection.yml) · [Update workflow](../../.github/workflows/update-inputs.yml) · [Update caller](../../starter/github/update-workflow.yml) |
| Compiled-packages caches | Verify and this repository's CI check and build jobs restore only locally compiled, unsigned packages, dropping signed paths public caches serve. Each job uses its own cache name. Verify on the default branch seeds Verify's cache; check and build save their own. Publish does not use them. | [Verify workflow](../../.github/workflows/verify.yml) · [CI workflow](../../.github/workflows/ci.yml) · [Compiled-cache actions](../../.github/actions/compiled-cache/) · [Starter caller](../../starter/github/pr-workflow.yml) |

## Starting and watching a run

A person can drive a run from No Mistakes's terminal screen, while an agent uses `project ship` on the same branch.

- **What goes in:** committed feature branch; agent supplies intent, hand push leaves No Mistakes to infer it.
- **What comes out:** disposable worktree runs Review, Test, Document, Lint, Push, PR and CI, then opens PR. For a stack layer, start, a passed ship or a refused finish prints the next stack step from the stack guide. `project ship` also says when pipeline commits leave the local branch behind.
- **Who uses it:** a hand start runs `git push no-mistakes <branch>`, then bare `no-mistakes` attaches or opens the wizard; an agent runs `project ship` (calls `no-mistakes axi run`).
- **What it relies on:** daemon, gate initialized once by `no-mistakes init`, runnable pipeline agent; without the remote, both ship commands stop early naming that command in the primary copy, and the doctor notes it. Worktree preparation is locked, so two ships prepare one worktree in turn.
- **What you can change:** route and intent text; an expired wait reattaches with `project ship`.

## Pauses, merge and cleanup

Review pauses only for a real choice; a green pull request means checks passed, not that anything merged.

- **What comes out:** at checks-passed `project status` prints review link and `project finish` command with PR and exact head.
- **Who uses it:** you or authorized agent runs finish; a branch behind default rebases and revalidates when the project sets `ci.rebase_behind`.
- **What it relies on:** live protection and checks on exact head; a changed branch refuses merge until reviewed. A rerun after an interrupted merge finishes the remaining steps when everything landed at the reviewed head, or says how many PRs landed and how to restack the rest.
- **What you can change:** solo or team protection and exceptions in `checks/protection.yml`; the standalone passed check can limit itself to the PR gate for a head merging into an integration branch, where only the gate ran.
- After merge, `project finish` prints `project remove` for leftover worktrees; it locks the worktree while checking, accepts rebased commits with identical patches, and names commits whose patches the merge lacks, including any added while removal waited.

## Compiled-packages caches

Each job keeps only what it compiled, so a later run skips recompiling those packages while public caches serve the signed ones. CI check and build share local composite actions for restoring and saving theirs.

- **What goes in:** unsigned paths added during a run, saved only when a missing one is worth restoring.
- **What comes out:** a small saved cache per job, restored by its own job.
- **Who uses it:** Verify on pull requests here and from the starter caller on the default branch, plus this repository's CI check and build jobs. Publish does not use these caches.
- **What it relies on:** GitHub's branch-scoped caches, so a run with no saved cache compiles everything locally. Verify keeps an inline copy because other projects call it, where a local action would resolve in their repository.

## What runs without you

Three optional GitHub pieces work around the pipeline. The PR gate checks every pull request, the protection audit runs daily, and the weekly input update opens a draft pull request when its check fails or a ready one when it passes. All three are one-time opt-ins, and a workflow change in a dated update note asks for the caller to be re-pinned. Main and tag runs are never cancelled.
