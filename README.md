# Nix flake templates for easy dev environments

[![built with nix](https://builtwithnix.org/badge.svg)](https://builtwithnix.org)

Ready-made Nix flake templates, each with a dev shell per language. Adopted templates also carry the playbook checks described in [`STRATEGY.md`](./STRATEGY.md).

Read the manual: [Introduction](./docs/src/index.md) · [Start a project from a template](./docs/src/start-template.md) · [Adopt the playbook checks](./docs/src/adopt-playbook.md) · [Check and ship a change](./docs/src/ship-changes.md) · [Opt into a manual](./docs/src/add-manual.md)

Published book: <https://cody-w-tucker.github.io/dev-templates/>

```shell
# init: add the template's files to the current project
nix flake init --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go"

# new: create my-new-project/ with the template's files
nix flake new --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go" my-new-project
```

Replace `go` with your template: `astro`, `bun`, `elixir`, `empty`, `go`, `nix`, `nextjs`, `nixos-vps`, `node`, `python`, `shell`. [Start a project from a template](./docs/src/start-template.md) lists each one.

## License

This project is licensed under the [Mozilla Public License 2.0](./LICENSE).
