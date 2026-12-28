# Start a project from a template

Each template gives you a fresh project directory with a Nix dev shell and the playbook baseline already wired in.

## What your choice gives you

Your template sets the language toolchain and linter for the new project. Opening the dev shell puts those packages and the locked playbook tools on `PATH`, while your source stays ordinary project files.

| For | Template identifier |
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

The identifier names the template, not the shell. Opening the first dev shell creates `checks/playbook.yml` for the adopted languages so you can commit it.

## Language-specific expectations

Every shell includes Prettier from your locked playbook version for Markdown you format on demand. No hook or pipeline step runs it automatically.

- **Python:** Lint requires type annotations on function parameters and return values.
- **Node, Bun, Go and Astro:** Lint fails on a switch with an unhandled case.
- **Node, Bun, Astro and Next.js:** Unawaited or misused async work warns in Astro and Next.js and shows as a non-failing hint in Node and Bun.
- **Node, Bun, Astro and Next.js:** Lint fails on files over 500 lines, nested ternaries, reassigned parameters and thrown non-Errors, and on import circles except in Astro.
- **Astro:** The template builds an agent-readable site with Markdown copies, `llms.txt`, a sitemap and a `robots.txt` policy that allows search and AI input while denying training. Initializing an Astro project preserves your existing setup and stops without overwriting conflicting files.
- **Next.js:** Initializing a Next.js project in an existing directory preserves your setup and stops without overwriting conflicting files.

## How it's built

- [Template registry](../../nix/templates.nix)
- [Starter templates](../../src/)
- [Markdown formatter](../../vendor/prettier/default.nix)
