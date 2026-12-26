# Protection and workflow changes

Read this when an update changes repository protection or the generated workflows.

Follow the update note, re-pin the generated callers, set any required repository secrets, and run the doctor.
The doctor's `project protect --status` check is live; an offline `note` is not adoption, so repeat it when GitHub is reachable.
Prove each required check on a pull request before a repository admin runs `project protect --apply` (or `--apply --team`), then confirm `project protect --status` passes (with `--team` when team protection is used); follow the update note for a declared `verify` exception.
For a `UPDATE_PR_TOKEN` update pull request, route it through the pipeline or exempt only that dedicated automation in the PR gate for the same repository and exact update branch; never exempt Verify instead of declaring that exception.
