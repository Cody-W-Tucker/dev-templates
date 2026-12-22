Pick the route before writing any repository file. Never edit the primary checkout without explicit direct-to-main authorization.

- Pull request (single change): run `project start <branch>` to create a worktree from the latest default branch. Do every edit and commit there, then run `project guide ship`.
- Stack (default for multi-part or cross-repo work): split the work into ordered layers, one reviewable pull request each, that merge to the default branch together. Run `project guide stack`.
- Direct to default branch (only when explicitly authorized): run the project's lint before committing, and do not push; the person runs whatever update or deploy comes next.
