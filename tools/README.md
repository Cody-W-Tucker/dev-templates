# tools

This directory holds the playbook's command-line tools. Each tool has its own directory with a `default.nix` recipe and scripts. `nix/import-dir.nix` loads each recipe as `packages.<name>`.

`tools/lib/` holds shared shell helpers. A tool lists the helpers it uses in `files`, and `nix/script.nix` concatenates them into one script.

Run a tool from this repository as `nix run .#<tool> -- <args>`. The default package is `project`, so `nix run . -- help` shows its commands.

## Tools

| Tool | Purpose |
| --- | --- |
| `playbook-agent-ready` | Checks built Astro output for `llms.txt`, Markdown copies, robots policy, sitemap, and JSON-LD. |
| `playbook-agents` | Prints shared playbook instructions and points an `AGENTS.md` at them (`show`, `init`, `adopt`), the rules for writing agent instruction files (`rules`), and every instruction layer an agent reads for a path (`layers`). |
| `playbook-agent-shell` | Wraps Bash to run agent commands in the baseline runtime plus the project dev shell, never `.envrc`. |
| `playbook-comments` | Inventories comments and verifies a comment ledger (`inventory`, `show`, `verify`). |
| `playbook-docs` | Seeds and checks a project manual and prints writing rules (`init`, `rules`, `check`). |
| `playbook-doctor` | Checks a project's playbook wiring and prints `ok`, `fix`, `note`, `gap`, and `offer` lines. |
| `playbook-fit` | Matches playbook lessons to the project's languages and prints reference rules for open pairs. |
| `playbook-harness` | Harness bridge for end-of-turn checks (`turn`), which run after any file change and on a worktree's first turn when its Nix files differ from upstream, and ast-grep diagnostics (`lsp`). |
| `playbook-integrations` | Lists, validates, and runs optional integration checks (`list`, `json`, `check`, `run`). |
| `playbook-lessons` | Lists and validates lesson records in `checks/lessons/` (`list`, `json`, `window`, `check`). |
| `playbook-lint` | Runs rule, skill, guidance, `nixperf`, and ast-grep checks and rejects `ast-grep-ignore`. |
| `playbook-lsp` | Starts the ast-grep language server with the project's resolved rule config. |
| `playbook-open` | Shell hook entry: links skills, points `AGENTS.md`, and writes `checks/playbook.yml` once. |
| `playbook-roots` | Reports roots no need explains, needs trees, and newly added roots (`needs`, `added`). |
| `playbook-rules` | Manages baseline languages and switched-off rules in `checks/playbook.yml` (`status`, `init`, `add`, `off`, `on`, `migrate`). |
| `playbook-skills` | Links playbook and integration skills into `.agents/skills` and `.claude/skills`. |
| `playbook-tools` | Symlink join of every playbook tool a project dev shell carries. |
| `playbook-turn-check` | Formats the files changed since the last commit with the project's formatter, and when Nix changed, reports untracked `.nix` files and NixOS hosts that no longer evaluate. |
| `project` | Project CLI for templates, worktrees, sprints, stacks, shipping, checks, workflows, and GitHub protection. |

## Shared helpers

`tools/lib/` holds helpers for rules, languages, integrations, roots, sgconfig resolution, skill frontmatter, and shared prose and delivery-line detection. Tools include only the helpers they list in their recipe's `files`.

Read [Check and ship a change](../docs/src/ship-changes.md), [Opt into a manual](../docs/src/add-manual.md), and [Track workarounds and roots](../docs/src/workarounds-and-roots.md) for the experience.
