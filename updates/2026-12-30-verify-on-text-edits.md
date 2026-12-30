# Editing a pull request's text no longer blocks its merge

The generated pull request workflow skipped Verify when only a title or description changed. GitHub counts required checks from the newest run of a workflow, so that skipped run hid the earlier pass and the merge was refused with `Required status check "Playbook CI / Verify" is expected`. Rerunning the earlier run did not help. The workflow now runs Verify on text edits too.

## Apply it

Only projects whose `.github/workflows/playbook-pr.yml` contains `Playbook CI base unchanged` need this. The caller lives in the project, so moving the playbook lock alone does not update it.

1. Update the playbook lock and note the new full `dev-templates` commit SHA.
2. Run `project pr-workflow <sha>` and save it as `.github/workflows/playbook-pr.yml`. Keep the project's own edits, such as `exempt-authors` on the `pr-gate` job, and leave the `verify` job out if `checks/protection.yml` declares the `verify` exception.
3. If a pull request is already blocked this way, close and reopen it to run every check again on the same commit.
