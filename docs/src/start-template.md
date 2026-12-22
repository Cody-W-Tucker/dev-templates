# Start a project from a template

Each template gives you a project directory with a dev shell for its language.

## What your choice gives you

Your choice sets the language toolchain in the new project. The project directory holds the template files. The dev shell holds the packages for that language.

The shell opens with those packages on `PATH`. Your edits stay ordinary project files.

## Which tools and checks you see

Each shell carries its language tools and its lint. The lint runs in the No Mistakes pipeline. Each shell also carries Prettier from the playbook version your project locks, for Markdown you format yourself. No hook, check or pipeline step runs it for you.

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

The linked directory shows what its shell carries. The identifier names the template, not the shell. Adopted templates also carry the playbook checks from [Adopt the playbook checks](adopt-playbook.md).

The Python template's lint requires type annotations on function parameters and return values.

The Astro template builds a site that agents can read. Its readable pages have a Markdown copy. The site serves `llms.txt`, `llms-full.txt`, a sitemap and a `robots.txt` policy. That policy allows search and AI input, and denies training. The lint runs `npm run check:agents`. It fails when any of these outputs is missing or uses a placeholder host.

Running `astro-init` keeps the template's `AGENTS.md` text and appends Astro's. It keeps your `.gitignore` entries and adds Astro's missing entries. When another generated file already exists, `astro-init` lists the conflicts and changes nothing. It names the package after your project directory. The lint and Prettier ignore `.agents/` and `.claude/`, so installed skills do not fail those checks.

An existing Astro project follows [agent-readable Astro sites](../../updates/2026-12-22-agent-readable-astro.md) to get the same result. It also follows [`astro-init` keeps existing files](../../updates/2026-12-22-astro-init-preservation.md) for the ignores `astro-init` cannot add on a re-run.

## Changing it

| To change | File |
| --- | --- |
| Template list | [nix/templates.nix](../../nix/templates.nix) |
| Template shell contents | [src/go/flake.nix](../../src/go/flake.nix) |
| Markdown formatter | [vendor/prettier/default.nix](../../vendor/prettier/default.nix) |
