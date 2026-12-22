# Green pull requests rebase when they fall behind

The playbook's protection requires branches to be up to date before merging, so a pull request that passed its checks turns `BEHIND` as soon as another one merges. No Mistakes only rebases such a pull request when the repository's trusted configuration asks it to. Every template's `.no-mistakes.yaml` now sets `ci.rebase_behind: true`, so the CI monitor rebases a green pull request that falls behind, revalidates it and pushes it again instead of leaving it unmergeable.

## Apply it

Add this to the project's `.no-mistakes.yaml` and land it on the default branch. No Mistakes reads `ci` settings only from the default branch, so the setting takes effect for runs after it merges.

```yaml
ci:
  rebase_behind: true
```
