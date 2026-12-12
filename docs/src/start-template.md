# Start a project from a template

Pick a template for your language. Copy its files, then open its dev shell.

## Pick a template

| For | Use |
| --- | --- |
| [Astro](../../src/astro/) | `astro` |
| [Bun](https://bun.sh) | `bun` |
| [Elixir](https://elixir-lang.org) | `elixir` |
| Anything, from scratch | [`empty`](../../src/empty/) |
| [Go](https://go.dev) | `go` |
| [Nix](https://nixos.org) | `nix` |
| [Next.js](https://nextjs.org) | `nextjs` |
| [NixOS VPS](../../src/nixos-vps/README.md) | `nixos-vps` |
| [Node.js](https://nodejs.org) | `node` |
| [Python](https://python.org) | `python` |
| Shell scripts | [`shell`](../../src/shell/) |

Open the linked directory to see what its shell carries.

## Copy the files

1. Run `nix flake init --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go"` in the current project.
2. Run `nix flake new --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go" my-new-project` to create a directory instead.
3. Replace `go` with your template name from the table.
4. Run `nix run "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*" -- init go` to use the `project` wrapper.

The template files appear in the target directory.

## Open the shell

1. Run `direnv allow` if you use [nix-direnv](https://github.com/nix-community/nix-direnv).
2. Run `nix develop` if you do not use nix-direnv.

The dev shell opens with the template packages available.

## Changing it

| To change | File |
| --- | --- |
| Template list | [nix/templates.nix](../../nix/templates.nix) |
| Template shell contents | [src/go/flake.nix](../../src/go/flake.nix) |
