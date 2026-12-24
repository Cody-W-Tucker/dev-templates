# skills

Read the root `AGENTS.md` first.

- Each skill is a directory `skills/<name>/` with `SKILL.md`. Start `SKILL.md` with YAML frontmatter whose string `name` matches the directory and whose string `description` says when to use it.
- Operator-invoked skills set `disable-model-invocation: true`. The model-invocable skills listed in `nix/playbook.nix` under `modelInvocableSkills` set `false`. `nix/checks/skills.nix` enforces both.
- Put long guides in `references/` inside the skill directory and link them from `SKILL.md`. Shared submission text lives in `skills/submission.md`.
- `nix/playbook.nix` packages every skill directory as a source tree. Do not add files inside `skills/<name>/` that should not ship to projects.
- Add a new skill directory and update `skills/README.md`. Add a model-invocable skill to `modelInvocableSkills` as well.
- Verify skill frontmatter with the `skills` flake check or `nix run .#playbook-lint`.
