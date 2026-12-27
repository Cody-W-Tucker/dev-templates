# Wire

A check only changes the work when it reaches the agent while it works.
Wiring connects each playbook tool to a place the agent already passes through, and every piece runs the version locked in the project's `playbook` input.

## Name the input

Every command in this skill reaches the tools as `playbook#<tool>`, which only resolves when the project's flake input is named `playbook`.
Find the input that locks the playbook before running anything:

```sh
jq -r '.nodes as $n | $n.root.inputs | to_entries[] | select((.value | type) == "string" and $n[.value].original.repo == "dev-templates") | .key' flake.lock
```

No output means the project has no playbook input yet; add one as below.
When it prints another name, rename that input to `playbook` in `flake.nix`, everywhere the flake refers to it, and in the lock, which keeps the locked revision:

```sh
old=<the name it printed>
jq --arg old "$old" '.nodes.root.inputs.playbook = .nodes.root.inputs[$old] | del(.nodes.root.inputs[$old]) | .nodes |= with_entries(.value.inputs |= (if . == null then . else map_values(if type == "array" and .[0] == $old then .[0] = "playbook" else . end) end))' flake.lock > flake.lock.new && mv flake.lock.new flake.lock
nix flake lock
```

`nix flake metadata` should then show `playbook` at the revision the old name had.

## Without an input

A project that should not carry the input, such as one with no flake, runs the newest published version instead.
`--inputs-from .` fails there, so every command is `nix run github:Cody-W-Tucker/dev-templates#<tool>`:

1. `playbook-rules -- add` names the languages, and `playbook-agents -- adopt` points `AGENTS.md` at the shared instructions, written with commands that work without an input.
2. The `lint` command in `.no-mistakes.yaml` runs `nix run github:Cody-W-Tucker/dev-templates#playbook-lint`.
3. `playbook-doctor` then checks this shape, and asks for no dev shell, flake check or turn check.

Nothing is pinned: Nix reuses a fetched version for up to an hour unless given `--refresh`, and a new rule can fail a change that has nothing to do with it.
Take the input when runs must be repeatable.

## Run the doctor

```sh
nix run --inputs-from . playbook#playbook-doctor
```

It checks each piece and prints one line per piece: `ok`, `fix` with why the piece matters, or `gap` for something the playbook cannot wire yet.
It also prints an `offer` line for each integration that applies and is not on the dev shell yet; offers never fail it and are handled in the Integrate step, not here.
Fix each `fix` line, then run it again, until it exits 0.
Report every `gap` line as it stands; do not write a workaround for one.

## Making the edits

The doctor says what is missing; this is how to add it to a flake you have not seen before.

- Add the input as `playbook`, with `inputs.nixpkgs.follows = "nixpkgs"`, then run `nix flake lock`.
- Reach the tools as `inputs.playbook.packages.${system}.<name>` inside the project's existing per-system helper; do not add a second one.
- The flake check is a `runCommandLocal` that changes into `${self}` and runs `playbook-lint`, then touches `$out`.
- `playbook-tools` goes in the default dev shell's `packages`, plus the language's map tools, and `playbook-open <languages>` from the same package is the one playbook line in its `shellHook`. It links the skills, points a new `AGENTS.md` at the shared instructions and names the rule baseline. Do not list the playbook's tools one by one: a tool added later would then never arrive.
- Declare a `formatter` output in the flake with `pkgs.treefmt.withConfig`, covering every language the project uses: `nixfmt` for `*.nix` everywhere, `ruff format` and `ruff check --fix --exit-zero` for Python, `gofmt` for Go, `mix format` for Elixir, `shfmt` for shell and the project's existing formatter (`biome` for node and bun, `prettier` for astro and nextjs) for JavaScript, TypeScript, CSS and JSON. Add `checks.formatting = formatter.check self;` so `nix flake check` fails on unformatted files, and set `.no-mistakes.yaml`'s `format` command to `nix fmt`. Existing projects adopt the same three pieces; `playbook-doctor` notes a flake without a `formatter` output and points here.
- The end-of-turn package is `turn-check = inputs.playbook.packages.${system}.playbook-turn-check;`. It first formats every file changed against HEAD, or the empty tree before the first commit, (plus untracked files) in every language the flake's `formatter` covers, passing them to the flake's own `formatter` output via `nix fmt -- <files>`, lists what it formatted without blocking, reports a formatter failure as a problem, and leaves a flake without a `formatter` untouched; then it lists untracked `.nix` files, which no evaluation can see, and in a flake with `nixosConfigurations` evaluates every host with iets, falling back to `nix`, reporting the flake or any host that no longer evaluates. The harness runs it when any tracked or untracked file changed since the previous turn and records state before running a check. On the first turn for a worktree it runs the Nix check once when a `.nix` file or `flake.lock`, tracked or untracked, differs from the merge base with origin's default branch, or from `HEAD` when there is no upstream branch; otherwise it only records the state. It resolves the flake's formatter once for the current system, caches its store path per Nix manifest in the harness state directory, and resolves again when a cached path is missing. When a `.nix` file or `flake.lock` changed it runs the playbook's `playbook-turn-check` format-only first with `PLAYBOOK_TURN_NIX_CHANGED=0` and `PLAYBOOK_TURN_FORMATTER=<cached formatter>`, records that state so the formatter's edits do not trigger another check, then runs `nix run .#turn-check` with `PLAYBOOK_TURN_NIX_CHANGED=1` and an empty `PLAYBOOK_TURN_FORMATTER` so the check lists untracked `.nix` files, evaluates hosts and runs any `lib.turnCheck` steps without formatting again. It records no state after that evaluation, so edits made while the check runs are checked on the next turn. Otherwise it runs the playbook's `playbook-turn-check` directly with `PLAYBOOK_TURN_NIX_CHANGED=0` and `PLAYBOOK_TURN_FORMATTER=<cached formatter>`, formats changed files with that binary without evaluating the flake, lists what it formatted, reports a formatter failure, stays quiet when the flake has no formatter, skips `lib.turnCheck` steps, and records the formatter's edits without advancing the saved Nix state, so a `.nix` edit made meanwhile is evaluated on the next turn. When the formatter cannot be resolved, for example a broken flake, the harness falls back to the full `nix run .#turn-check` without the second save; one extra check is acceptable, a lost edit is not. Projects without a `turn-check` package get no check. The cached formatter is re-resolved when a `.nix` file or `flake.lock` changes, so a formatter derivation that embeds another project file (for example a treefmt config read at build time) keeps formatting with the old rules until a Nix file changes. Keep such settings inline in Nix or in files the tools read at run time (`ruff.toml`, `biome.json`); the pipeline's `checks.formatting` still catches any miss. A direct `nix run .#turn-check` or an unset `PLAYBOOK_TURN_FORMATTER` still formats with `nix fmt` and evaluates everything when `PLAYBOOK_TURN_NIX_CHANGED` is unset or nonzero. Warnings, the workarounds check and builds are left to `nix flake check` in the pipeline. A project whose code no language server checks for compile errors adds the compile as a step: `turn-check = inputs.playbook.lib.turnCheck { inherit pkgs; steps = [ <package> ]; };` runs the playbook's check, then each step, each exiting 1 with its report on stdout when the agent must act.
- Lint runs in the pipeline, never at the end of a turn: the `lint` command in `.no-mistakes.yaml` runs `nix flake check`, which runs `playbook-lint` and `checks.formatting`, then the language's own linter, as a template's `packages.lint` does with `nix flake check && nix run .#lint`. Lint only checks; it never rewrites files. In a flake with `nixosConfigurations`, `review.path_instructions` for `**/*.nix` and `flake.lock` has the reviewer run `playbook-roots added` and raise each root and need it lists as an ask-user finding, as the nixos-vps template's `.no-mistakes.yaml` does.
- Nothing in the project wires a harness: the system configuration enables `programs.playbook` from the playbook's `homeManagerModules.default` once, and every harness then runs the project's end-of-turn check when a turn ends and `playbook-lsp` while it edits. Claude Code, Codex and Antigravity also run ratchet before each tool call, and OpenCode before each shell command, so a rule compiled from the project's markdown guidance can block the call or hold it for approval.
- With `programs.playbook.shell` enabled, every command an agent runs gets the playbook's baseline runtime (Bash, the core utilities, Git, jq, ripgrep, Python with PyYAML, Node.js, yq, strings and xxd), with the flake's default dev shell loaded on top and cached per state of the flake's `.nix` files and lock. It never reads `.envrc`, so anything an agent needs belongs in the dev shell, not in `.envrc`. The dev shell carries only what this project needs beyond the baseline; do not write a runtime wrapper of the project's own.
- A Nix project with workaround probes merges `inputs.playbook.lib.workaroundProbes self.nixosConfigurations` into each system's `checks` (`//` inside `forEachSupportedSystem`). Any other flake declares workarounds in a root `workarounds.nix` and merges `inputs.playbook.lib.workaroundChecks { inherit pkgs; today = self.lastModifiedDate; workarounds = import ./workarounds.nix { inherit pkgs; }; needs = import ./needs.nix; }` the same way.
- When the project is the system configuration that enables `programs.playbook`, the harness already installs the locked skills, and `playbook-skills` leaves out each one it finds installed at the same version.
- The pipeline's lint command runs `nix flake check` and any project lint from a clean worktree, through `nix develop` with no approved `.envrc`.
- `AGENTS.md` carries only a pointer to `playbook-agents show`, which prints the shared instructions of the locked version. In a project with an `AGENTS.md`, run `nix run --inputs-from . playbook#playbook-agents -- adopt`, then delete the sections it names wherever they repeat the playbook, keeping what is particular to this project, and rewrite the rest by `playbook-agents -- rules`. `playbook-rules init`, which `playbook-open` runs, writes `checks/playbook.yml` once and does nothing after that, whatever languages it lists.
- Do not copy a `## Decisions` section into `AGENTS.md`: the shared instructions already say code carries no comments and a decision the project must keep goes in `docs/decisions.md`, one entry per decision with its reason, or where the project's `AGENTS.md` says. Only when a project records decisions elsewhere, name that place in `AGENTS.md` as an override, so the no-comments message and step resolve to it.
- In an existing project, use `nix run --inputs-from . playbook#playbook-rules -- add` to name the baseline for its languages, later `add <language>` for one it takes on, and `off <id> <reason>` for a rule it does not want; the languages listed to `init` change nothing there. Commit `checks/playbook.yml`; nothing of the baseline is copied in. A project that still runs `checks/sgconfig.yml` without `checks/playbook.yml` runs `playbook-rules migrate` first, which keeps its own rules and names the baseline.
- `playbook-lint` replaces a project's own `ast-grep scan`, `ast-grep test` and `ast-grep-ignore` ban. It checks that every rule switched off says why, runs the tests in `checks/tests` and, when `checks/tests/__snapshots__` exists, compares each snapshotted rule's output with its snapshot, scans with the baseline `checks/playbook.yml` names plus the project's own rule directories, and fails on an `ast-grep-ignore` in any file a rule checks and on a tracked `SKILL.md` whose frontmatter is not valid YAML with a string `name` and `description`; it also runs `ratchet lint` over the project's guidance files, which typechecks rule blocks and their examples and reports conflicts, unchecked claims and stale references; in a Nix project (no `checks/playbook.yml`, or one naming `nix`), it also runs `nixperf lint` at warning severity and above and fails on warnings, forwarding `--fix` as `-fix` and limiting explicit file arguments to directories and `*.nix` files; a rule's `ignores` and files no rule's language covers, such as prose, are outside the ban. Cite this line when a reviewer asks where a replaced check went.

## Repository protection

When `origin` points at github.com, the doctor runs `project protect --status` and reports `ok` or `fix` from the live repository. When GitHub is unreachable, logged out or not authorized, it prints `note protection: not verified` instead of a false `fix`; that note is not full adoption, so repeat the check when GitHub is reachable and do not report the project ready until it passes.

For a GitHub repository:

1. Run `project pr-workflow <full-dev-templates-commit-SHA>` and save it as `.github/workflows/playbook-pr.yml`. It runs both the shared PR gate (**Playbook PR gate / No Mistakes**) and independent CI (**Playbook CI / Verify**), so a test pull request reports those two required checks.
2. Run `project audit-workflow <full-dev-templates-commit-SHA>` and save it as `.github/workflows/protection.yml`; add `--team` for a team repository. The scheduled run calls `project protect --status` with `PROTECTION_READ_TOKEN`, a repository secret with read-only repository administration, checks, actions, contents and pull request access.
3. Run `project update-workflow <full-dev-templates-commit-SHA>` and save it as `.github/workflows/update-inputs.yml`. Set `UPDATE_PR_TOKEN` to a dedicated narrow token that can write this repository's contents and pull requests, with no admin access, used only to publish update pull requests; never pass it to pull request checks. That token's identity has no No Mistakes attestation, so route its update pull request through the pipeline or add an exemption to the `pr-gate` job only, scoped to the same repository, the exact update branch and that dedicated bot login; never exempt Verify instead of declaring the exception below.
4. Prove both checks on a test pull request before requiring them; `project protect --apply` refuses until each required check has succeeded on the same recent pull request head. Preview with `project protect`; then a repository admin runs `project protect --apply` (or `--apply --team`). It creates or extends its own repository ruleset, turns on deletion of merged branches, tightens Actions and workflow permissions, and leaves other rulesets alone. Verify with `project protect --status` (or `--status --team`).
5. Choose solo (the default, no approving review required) or `--team` (one approving review, dismissing stale reviews and approving the last push), and keep that choice consistent in `project protect` and the audit caller. In a GitHub organization on Team or Enterprise, an owner can require the shared workflows or their checks for repositories with an organization ruleset, including its required-workflow rule where available; organization rulesets add to repository rulesets and only organization owners can edit them. `project protect --status` reads effective rules from organization rulesets and classic branch protection too, while `--apply` manages only the repository's own ruleset and settings.

When a repository cannot meet one requirement, commit `checks/protection.yml` with the person's agreement and a reason for each exception:

```yaml
exceptions:
  verify: "The flake needs a private input, so shared CI cannot evaluate it; No Mistakes runs the lint and builds."
  rulesets: "A private repository on a GitHub plan without rulesets."
```

`verify` drops only the **Playbook CI / Verify** requirement; leave the `verify` job out of the PR caller too. If classic protection or another ruleset still requires Verify, `--status` reports it until you remove it there; applying protection drops it only from the managed ruleset. `rulesets` counts only while GitHub itself says the plan lacks them, and `project finish` then requires the latest run of each required check to have passed on the reviewed head. The file is read from the default branch, so a pull request cannot exempt itself; merge the one that adds it on GitHub. An unreadable or malformed file fails closed. Every other requirement still applies, so team protection still needs rulesets: `--apply --team` refuses while rulesets are waived, and `--status --team` cannot pass without them.

Limitations: the ruleset protects the default branch, not stacked intermediate branches. The gate reads the No Mistakes declaration from PR text and the calling workflow is repository code, so both are review surface; the setup does not distinguish a person from agents sharing their credentials. To reserve merging for maintainers, give agents a separate identity and use a separate GitHub rule restricting who can update the default branch, with an exception for maintainers rather than for checks. The audit is scheduled and detects drift after it happens, and its token stays read-only. A GitHub login that cannot read repository administration, rulesets or Actions settings leaves protection unverified, not adopted.

## The editor

The doctor cannot see an editor.
Where the project carries editor settings, point the language server configuration at `playbook-lsp` for the languages the rules cover.
