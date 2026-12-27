# playbook Strategy

## Vision

`playbook` is a standalone set of starter Nix flake templates, deterministic checks, PR/CI verification pipelines, and agent skills that any project can adopt directly.
It gives developers and coding agents a shared baseline so rules are enforced by tools instead of piled-up prose, and every project receives improvements through its `playbook` flake lock.

### What every project runs

Everything here is working infrastructure, not an example to adapt: starter templates per language, deterministic checks, language server diagnostics, end-of-turn evaluation hooks, verification workflows, and project skills.
Each check ships with what puts it in front of the agent while it works (`playbook-lsp` in the editor or harness, `playbook-turn-check` at the end of a turn) and gates changes before merge (`playbook-lint` in `nix flake check` and the `no-mistakes` pipeline).
It stays small, because everything an agent carries costs attention in every session, so the shared baseline holds only what applies broadly and belongs here as a working mechanism rather than advice.
The playbook is the floor, not the ceiling: a project adds rules for its own domain beside the playbook's in `checks/rules/`, and never copies or edits the playbook's.
Rules, shared agent instructions (`playbook-agents`), and tools live in one place here, and a project runs them from the version it locks in `flake.lock` (or from the newest published version when it carries no lock).
A project names the languages whose baseline it takes in `checks/playbook.yml` and may switch a rule off with a recorded reason; if a rule is wrong across projects, it is changed here for everyone rather than forked downstream.
Moving the lock is the whole update: new and changed rules, instructions, and tools arrive together, and changes that require downstream edits ship an update note in `updates/` only when a lock-only update cannot suffice.

### Starter templates and adoption

Every template under `src/` (`astro`, `bun`, `elixir`, `empty`, `go`, `nextjs`, `nix`, `nixos-vps`, `node`, `python`, `shell`) gives a new project a Nix dev shell for its language with the playbook baseline already wired: `playbook-tools` on the shell, `playbook-open` in the shell hook, `playbook-lint` in `checks`, `packages.turn-check`, an `AGENTS.md` pointer to `playbook-agents`, and `.no-mistakes.yaml`.
Existing projects adopt the same baseline once through `playbook-bootstrap` and `playbook-doctor`: wiring the `playbook` flake input, initializing `checks/playbook.yml`, clearing comments that belong in decision records or code structure (`playbook-comments`), reviewing existing tests, and choosing any optional integrations.
Upgrades run through `nix flake update playbook` and `playbook-update`, which reconciles any switched-off rules and new findings against the new revision.

### Deterministic checks and feedback in the moment

Agents work freely and hear from a rule only when their code triggers it, with a message that explains why the pattern is wrong here so the agent fixes the cause instead of working around the check.
- `playbook-lint` and `playbook-lsp` enforce ast-grep baseline rules per language (`checks/rules/<language>/`), refuse `ast-grep-ignore`, and block local rules that shadow playbook rule IDs; language- and framework-specific diagnostics stay with each language's own linter in the pipeline.
- `playbook-turn-check` and `homeManagerModules.default` (`playbook-harness`, plus `playbook-agent-shell`) format every file changed in a turn with the flake's `formatter`, evaluate Nix expressions and `nixosConfigurations` when `.nix` files or `flake.lock` changed, and list untracked `.nix` files. Formatting at turn end means formatting never costs a No Mistakes lint fix round.
- `nix/workarounds.nix` tracks dated NixOS, Home Manager, and flake workarounds with removal steps, affected files, and optional `probe` checks so obsolete workarounds warn on every build and are removed once upstream fixes land.
- `playbook-roots` and `nix/needs.nix` identify external entry points (`roots`) not yet explained by a user-facing need so unverified entry points surface in review.

### Verification and shipping (`no-mistakes`)

Changes travel in a dedicated worktree through the `no-mistakes` PR/CI pipeline (`project start`, `project ship`, `project status`, `project finish`, `project protect`, `.no-mistakes.yaml`, and reusable GitHub workflows).
Automated checks, language linters, and review gate every pull request; the exact reviewed head then squash-merges, by the person or by an agent the person has authorized to merge.
When a change touches behavior a user meets directly, `playbook-verify` pairs deterministic flake checks with scenario verification driven the way a user or caller experiences it—a throwaway VM for system configurations, a real browser for websites, sample runs for automations, or stateful model runs—rather than accumulating redundant unit tests.
The agent that writes a change never verifies it: the `no-mistakes` pipeline does, with its own review and test agents in its own worktree. Public copy, spending, and sending always wait for a person.

### Project-level skills

Working agents can load five model-invocable project skills whenever a task calls for them:
- `playbook-invariants`: names the states, allowed moves and rules only the project knows, then protects each with the smallest type, guard or check. Lint covers the mistakes visible in any code.
- `playbook-report-issue`: offers to file a bug report when a playbook check, skill, or tool behaves incorrectly, sending only after the person agrees.
- `playbook-request-feature`: proposes upstreaming a new cross-project rule, check improvement, or lesson discovered in a project back to the playbook once the person approves.
- `playbook-ship`: chooses the route before writing a repository file, splits multi-part work into stacked pull requests, and submits, monitors, and finishes a change through `project ship`.
- `playbook-workarounds`: guides declaring dated workarounds in `nix/workarounds.nix` and resolving warnings when a workaround becomes obsolete or past review.

Operator-invoked skills (`playbook-bootstrap`, `playbook-update`, `playbook-verify`) handle onboarding, upgrades, and verification setup.

### Scope and optional integrations

The playbook targets Git repositories built with Nix flakes and NixOS/Home Manager systems, with floating `nix run` support for repositories without a `playbook` input.
Optional integrations in `integrations/<name>/` (such as `langfuse` for querying harness traces, `ghost` for website brand guidance, and `tear` for stateful model testing) package outside tools with applicability rules and skills so projects can opt into only what they need.
The playbook holds itself to its own checks: its templates, rules, scripts, skills, and documentation pass its own lint and flake checks.

A change aligns when it turns a recurring lesson into a deterministic check or template improvement, delivers updates cleanly through the flake lock, verifies changes against real user scenarios and `no-mistakes` gates, or keeps agent instructions concise and mechanism-backed.
A change should be resisted when it adds a rule without clear fault and origin, duplicates what a language linter already checks, copies playbook rules or shared instructions into downstream repositories, or lets the agent that wrote a change verify it in place of the pipeline.
