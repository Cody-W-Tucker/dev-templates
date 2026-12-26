# tools

This directory holds the playbook's command-line tools. Each tool has its own directory with a `default.nix` recipe and scripts. `nix/import-dir.nix` loads each recipe as `packages.<name>`.

`tools/lib/` holds shared shell helpers. A tool lists the helpers it uses in `files`, and `nix/script.nix` concatenates them into one script.

Run a tool from this repository as `nix run .#<tool> -- <args>`. The default package is `project`, so `nix run . -- help` shows its commands.

## Tools

`nix flake show` lists every tool under `packages.<system>.<name>`, named after its directory. Each tool's usage message or script in `tools/<name>/` describes what it does and the arguments it takes.

## Shared helpers

`tools/lib/` holds helpers for rules, languages, integrations, roots, sgconfig resolution, skill frontmatter, and shared prose and delivery-line detection. Tools include only the helpers they list in their recipe's `files`.

Read [Check and ship a change](../docs/src/ship-changes.md), [Opt into a manual](../docs/src/add-manual.md), and [Track workarounds and roots](../docs/src/workarounds-and-roots.md) for the experience.
