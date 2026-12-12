# Start a project from a template

Pick a template and copy its files into your project. Then open its dev shell.

## Pick a template

| For | Use |
| --- | --- |
| [Astro](../../src/astro/) | `astro` |
| [Bun](https://bun.sh) | `bun` |
| [Elixir](https://elixir-lang.org) | `elixir` |
| Anything, from scratch | [`empty`](../../src/empty/) |
| [Go](https://go.dev) | [`go`](../../src/go/) |
| [Nix](https://nixos.org) | [`nix`](../../src/nix/) |
| [Next.js](https://nextjs.org) | [`nextjs`](../../src/nextjs/) |
| [NixOS VPS](../../src/nixos-vps/README.md) | `nixos-vps` |
| [Node.js](https://nodejs.org) | [`node`](../../src/node/) |
| [Python](https://python.org) | [`python`](../../src/python/) |
| Shell scripts | [`shell`](../../src/shell/) |

Open the linked directory to see what its shell carries. Add or remove packages as you see fit; the template is boilerplate.

## Copy the files

To add a template to the current project, run:

```shell
nix flake init --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go"
```

To create a new project directory instead, run:

```shell
nix flake new --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#go" my-new-project
```

Replace `go` with your template. The `project` program wraps both forms:

```shell
nix run "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*" -- init go
nix run "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*" -- new go my-new-project
```

## Open the shell

If you use [nix-direnv](https://github.com/nix-community/nix-direnv), run `direnv allow`. Otherwise run `nix develop`.
