# Review flags weakened rules

Review now flags a rule change in this repository that narrows what a rule catches, lowers its severity, deletes a rule, or removes or weakens an invalid test case without a stated reason. The same entries are seeded into new projects from `starter/no-mistakes-docs.yaml`. A lock update does not change a project's own `.no-mistakes.yaml`, so an existing project that keeps rules in `checks/rules/` still needs the entries merged in by hand. The two entries stay separate because the matcher supports `dir/**` and no braces.

## Apply it

Projects that keep rules in `checks/rules/`:

1. Add the two entries below to `review.path_instructions` in the project's `.no-mistakes.yaml`, keeping its unrelated instructions.
2. Land the change on the default branch. No Mistakes reads `path_instructions` from the default branch, so the entries take effect for runs after it merges.

```yaml
    - path: "checks/rules/**"
      instructions: |
        Compare each changed rule with the base branch. Raise an ask-user finding for a deleted rule, a narrowed pattern, a new exclusion
        or a lowered severity, unless the intent or a commit message gives the reason. Name the code the rule no longer catches.
        A rule that only got stricter needs no finding.
    - path: "checks/tests/**"
      instructions: |
        Compare the cases with the base branch. Raise an ask-user finding for an invalid case that was removed, weakened or moved to valid,
        unless the intent or a commit message gives the reason. Name the code that would now pass.
```
