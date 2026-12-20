# Repository protection moves into the playbook

A project's PR gate now runs both required checks, its protection is checked live, and merging through `project finish` requires that protection. The reusable workflow callers are pinned by commit SHA, so moving the playbook lock alone is not the whole update.

- `project pr-workflow <sha>` now prints both the shared PR gate (`Playbook PR gate / No Mistakes`) and independent CI (`Playbook CI / Verify`) checks.
- `project audit-workflow <sha> [--team]` prints a scheduled workflow that runs `project protect --status` daily and on demand. It needs a `PROTECTION_READ_TOKEN` repository secret with read-only repository administration, checks, actions, contents and pull request access.
- `project protect [--status|--apply] [--team]` previews, checks or installs the protection ruleset. Without `--team` it is the solo baseline with no approving review required; `--team` requires one approving review, dismissing stale reviews and approving the last push for a team repository. Applying requires squash merges enabled and refuses until both required checks have succeeded on the same recent pull request head. It creates or extends the repository's own Playbook PR protection ruleset, turns on deletion of merged branches, tightens Actions and workflow permissions, and leaves other rulesets alone.
- `project protect --status` checks the live GitHub settings: effective branch rules including organization rulesets and classic branch protection, repository merge settings, Actions workflow permissions and whether action uses are SHA-pinned. `project ship` warns when protection is unverified, and `project finish` refuses to merge until it passes.
- `project update-workflow <sha>` now passes `UPDATE_PR_TOKEN`. Set it to a dedicated narrow token that can write contents and pull requests on this repository, with no admin access; it is required to publish update pull requests and must never be passed to pull request checks. The pull request is opened by that token's identity, which has no No Mistakes attestation, so either route it through the No Mistakes pipeline or add a narrowly scoped dedicated-automation exemption to the PR gate only.
- `playbook-doctor` now runs `project protect --status` when the repository has a GitHub origin. When GitHub is unreachable, logged out, unauthorized or unable to read rulesets and Actions settings, it prints `note protection: not verified` instead of a false fix. An unverified note is not full adoption: repeat the check when GitHub is reachable with read access to repository administration and do not call the project fully adopted until it passes.

## Apply it

Use the existing review process to land the workflow changes first. If the new `project finish` blocks this initial migration, merge the reviewed workflow PR on GitHub under the existing rules. The audit checks workflows on the remote default branch, even when you run it in a worktree. Pin all external actions before applying the policy.

1. Update the playbook lock and note the new full `dev-templates` commit SHA. Moving the lock does not update workflow callers, which are pinned separately.
2. Re-pin the generated callers with the new revision:
   - `project pr-workflow <sha>` saved as `.github/workflows/playbook-pr.yml`; it now prints both the PR gate and independent CI jobs, reporting `Playbook PR gate / No Mistakes` and `Playbook CI / Verify`.
   - `project update-workflow <sha>` saved as `.github/workflows/update-inputs.yml`.
   - `project docs-workflow <sha>` saved as `.github/workflows/docs.yml` for existing projects that publish the docs book; its publish condition now publishes only from the default branch.
   - `project audit-workflow <sha>` saved as `.github/workflows/protection.yml`; add `--team` for a team repository.
3. Set the repository secrets:
   - `PROTECTION_READ_TOKEN`: read-only access to repository administration, checks, actions, contents and pull requests, for the audit workflow.
   - `UPDATE_PR_TOKEN`: a dedicated narrow token with contents and pull requests write access, no admin access, used only to publish update pull requests. Keep it out of pull request checks and any workspace untrusted pull request code can run in.
4. Decide how the update pull request passes the PR gate. `UPDATE_PR_TOKEN` opens it as that token's identity, which has no No Mistakes attestation, so either route the update pull request through the No Mistakes pipeline or explicitly exempt that dedicated automation in the `pr-gate` job of `.github/workflows/playbook-pr.yml` only, scoped to the same repository, the exact update branch (`update/flake-lock` or your custom `branch`) and the dedicated bot login only:

   ```yaml
   with:
     exempt-authors: ${{ github.event.pull_request.head.repo.full_name == github.repository && github.event.pull_request.head.ref == 'update/flake-lock' && github.event.pull_request.user.login == '<bot-login>' && '<bot-login>' || '' }}
   ```

   Never exempt an ordinary agent login, never use a branch-only exemption, and never exempt **Playbook CI / Verify**; Verify must still pass and prove the updated lock.
5. Pick solo or team protection: use the default `project protect` and `project audit-workflow` for a solo repository, or add `--team` to both for a team repository that requires one approving review, dismisses stale reviews and approves the last push. Keep that choice the same in `project protect --status` and the audit caller.
   A repository that cannot meet one requirement commits `checks/protection.yml` with a reasoned exception: `verify` when shared CI cannot evaluate the flake, such as one with a private input, and then leaves the `verify` job out of its caller; `rulesets` when the GitHub plan has none. It counts once it is on the default branch. See `skills/playbook-bootstrap/references/wire.md`.
6. Prove both checks on a real test pull request before requiring them: **Playbook PR gate / No Mistakes** and **Playbook CI / Verify** must both report and succeed on the same recent pull request head; `project protect --apply` refuses until they do. Preview the ruleset with `project protect`; then a repository admin runs `project protect --apply` (or `--apply --team`). It requires squash merges enabled, then creates or extends the Playbook PR protection ruleset, enables deletion of merged branches, sets Actions workflow permissions read-only and disables Actions approval of pull request reviews, and requires SHA-pinned actions when the repository's workflows are already pinned. Run `project protect --status` (or `--status --team`) and confirm it reports Playbook PR protection effective.
7. Run `playbook-doctor`. Its protection line must report `ok` from the live GitHub check, not `note protection: not verified`. If it could not verify protection, fix network or token access and repeat before reporting the project fully adopted.

## What changes for the project

- The ruleset protects the default branch only, not stacked intermediate branches; keep the project's own review process for those branches.
- The PR gate checks the No Mistakes declaration against the PR head; that declaration is editable PR text, not cryptographic proof of a run. The calling workflow is also repository code, so review changes to it like any other check.
- This setup does not distinguish a person from agents using their credentials. To reserve merging for maintainers, give agents a separate identity and use a separate GitHub rule restricting who can update the default branch, with an exception for maintainers, not an exemption from required checks. Until configured, the maintainer-only merge step remains a convention.
- Keep `PROTECTION_READ_TOKEN` read-only. GitHub can hide bypass lists from callers without write access to the ruleset. When that happens the scheduled audit reports incomplete verification. Check `project protect --status` locally with a ruleset administrator's login; do not put that credential in Actions.
- In a GitHub organization, an owner on GitHub Team or Enterprise can create an organization ruleset, including the required-workflow rule where available, to require shared workflows or their checks across selected repositories. Organization rules add to repository rulesets and only organization owners can edit them; decide with the owner whether to keep the per-repository callers or rely on an organization required workflow. `project protect --status` reads effective rules from organization rulesets and classic branch protection, while `--apply` manages only the repository's own Playbook PR protection ruleset and repository or Actions settings and never edits organization rulesets; still keep the audit workflow and its live verification.
- The doctor's offline, unauthenticated or unsupported-settings note is deliberately not a failure and also not proof; `project finish` still requires live protection verification before merging.
