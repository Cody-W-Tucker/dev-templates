# Verify keeps a small cache and runs on the default branch

Verify now saves only the packages a project compiles itself, instead of everything a build used. A pull request can restore only its own cache or the default branch's, so the generated caller also runs Verify on the default branch to keep one ready. It also skips Verify when only a pull request's title or description changes, and a new push cancels the outdated Verify run.

## Apply it

Only projects with `.github/workflows/playbook-pr.yml` need these changes. The caller is pinned by commit SHA, so moving the playbook lock alone does not update it.

1. Update the playbook lock and note the new full `dev-templates` commit SHA.
2. Run `project pr-workflow <sha>` and save it as `.github/workflows/playbook-pr.yml`. Keep the project's own edits, such as `exempt-authors` on the `pr-gate` job, and leave the `verify` job out if `checks/protection.yml` declares the `verify` exception.
3. If the default branch is not `main` or `master`, change `branches` under `push` to its name.
4. If another workflow already runs the shared Verify workflow on the default branch, remove one of the two.
5. After merging, confirm that Verify ran on the default branch. The first run compiles everything, so expect it to be slow. Later pull requests restore its cache.
