# Agent file rules and no direct-to-main route

The shared instructions no longer offer a direct-to-main route: repository protection rejects direct pushes, so every change reaches the default branch through a pull request. `playbook-agents rules` now prints the rules for writing `AGENTS.md`, `CLAUDE.md` and `.no-mistakes.yaml` step instructions. The shared instructions mark delivery as applying only to an agent delivering a change, because No Mistakes pipeline steps read the same files.

## Apply it

Every adopting project:

1. Run `nix run --inputs-from . playbook#playbook-agents -- rules` and rewrite the root `AGENTS.md` by it.
2. Delete any direct-to-main route from `AGENTS.md` and folder instruction files.
3. Delete delivery from `AGENTS.md` (worktree creation, ship, finish, merge authorization, "run nothing the pipeline runs"). Delete worktree-location instructions too: a session the harness opened in its own worktree works there, and `project start` falls back to `$XDG_DATA_HOME/worktrees/<absolute repository path>/<branch>` when worktrunk cannot create the worktree beside the repository, such as a checkout in `/etc/nixos`. Keep any other project-specific delivery override only as a condition, such as "When you start a change for the person: ...".
4. Move procedures, such as manual verification steps, into skills.
5. In `.no-mistakes.yaml`, replace any step instruction that points at a section of `AGENTS.md` with the skill or command it should use.
