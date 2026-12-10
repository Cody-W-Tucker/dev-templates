# Nix flake templates for easy dev environments

[![built with nix](https://builtwithnix.org/badge.svg)](https://builtwithnix.org)

```shell
# init: add the template's files to the current project
nix flake init --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#${ENV}"

# new: create my-new-project/ with the template's files
nix flake new --template "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*#${ENV}" my-new-project
```

`${ENV}` is a template from the table below. The flake's default package, `project`, wraps both:

```shell
nix run "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*" -- init go
nix run "https://flakehub.com/f/Cody-W-Tucker/dev-templates/*" -- new go my-new-project
```

## The playbook

These templates are becoming the starter template of the playbook described in [`STRATEGY.md`](./STRATEGY.md): deterministic checks that correct an agent in the moment instead of a growing list of instructions.
An adopted template's first dev shell writes `checks/playbook.yml`, which names the languages whose starter rules the project takes. Commit it; the rules themselves run from the locked playbook, so the language server shows them while the agent edits, and `nix flake check` runs them with the project's own rules in `checks/rules` in the No Mistakes pipeline without a copy in the repository.
So far that is [`astro`](./src/astro/) and [`nixos-vps`](./src/nixos-vps/).
The starter rules carry the playbook's taste, the stances no language or framework linter takes: no comments, no checker silenced in code, logging is not handling an error, no side effects at import time, and every subprocess wait bounded. Everything a language's own linter already checks is left to that linter. [`lessons/`](./lessons/) records where each rule came from.

The agents hear from those checks through `homeManagerModules.default`, enabled once in the system configuration:

```nix
{
  imports = [ inputs.dev-templates.homeManagerModules.default ];
  programs.playbook.enable = true;
}
```

When a turn ends in Claude Code, Codex, OpenCode, Pi or Antigravity and the project's `.nix` files or `flake.lock` changed since the previous turn, it runs the project's `nix run .#turn-check` and hands the report back to the agent. The turn check answers only whether the project still evaluates: `.nix` files git does not track, and any host that no longer evaluates. Warnings and builds come from `nix flake check` in the pipeline. Lint and the language's own linters run in the No Mistakes pipeline. In Claude Code, OpenCode and Pi (and Grok with `programs.playbook.grok`) it also shows the project's rules as language server diagnostics while the agent edits. A project without a `turn-check` package or rules gets nothing.

### Docs

A project whose users need a manual runs `playbook-docs init` once. It seeds `docs/` with an mdBook book, the rules for writing it from the user's request rather than the code, and a link checker that fails the build on a dead link. It prints the No Mistakes `document` instructions and the flake check to add. `project docs-workflow <sha>` prints a caller that builds the book on pull requests and publishes it to GitHub Pages from `main`. Docs stay opt-in; no template seeds a book.

### Dated workarounds

A NixOS or Home Manager configuration imports `nixosModules.workarounds` or `homeManagerModules.workarounds` and declares each temporary workaround beside the code it changes:

```nix
{
  playbook.today = inputs.self.lastModifiedDate;
  playbook.workarounds.example-unstable = {
    reason = "Stable ships an older example than its data needs, so services.example.package tracks unstable.";
    upstream = "https://github.com/NixOS/nixpkgs/issues/<n>";
    reviewBy = "2027-02-27";
    breaks = "The example service refuses to start against data the newer version wrote.";
    undo = "Revert services.example.package to pkgs.example in this module.";
    obsolete = lib.versionAtLeast pkgs.example.version "2.0";
  };
}
```

Every build warns once a workaround is obsolete or its review date has passed. Where the breakage reproduces in a build sandbox, the entry also carries a `probe`, the program that reproduces it, and the flake merges `lib.workaroundProbes` into its checks, so `nix flake check` fails once upstream fixes it. Each entry also carries `undo`, the exact removal edit, and `files`, the other files it changes, and every warning repeats them with what breaks and the steps to remove it. An entry that protects a need names it in `keeps`, and its removal steps drive that need's experience. In a flake without the module system, in any language, declare entries in a root `workarounds.nix` and merge `lib.workaroundChecks { pkgs; today; workarounds; needs; }` into `checks`. `lib.workaround { name; reason; upstream; reviewBy; today; breaks ? null; undo ? null; files ? [ ]; obsolete ? false } value` returns a single `value` with the same warnings. [`nixos-vps`](./src/nixos-vps/) uses the module. The `playbook-workarounds` skill tells an agent what needs an entry, what `breaks` must say, and how to write a predicate that observes what the consumer actually uses.

### Needs

The code is the map: each template's dev shell carries its language's dependency and dead-code tools, such as `deadnix` and `nix-tree` for Nix, `vulture` and `pydeps` for Python, `deadcode` for Go and `knip` for JavaScript. They stop at a root, something nothing in the project uses because its user is outside it, and the reason a root is there usually lives only in someone's memory. A need records it where it is not obvious: the experience someone relies on, and the roots that serve it.

```nix
playbook.needs.sign-up = {
  experience = "A visitor signs up and gets the welcome email within a minute.";
  servedBy = [ "services.example" ];
};
```

A need can cover roots by where they are declared instead of listing them: `at` takes locations as `playbook-roots` prints them after each root, such as a file, a directory or a label a module was given, and every root declared there or below serves the need. `partOf` names the need it is a part of, and `playbook-roots needs [NAME]` prints the needs as a tree, each with its experience and the roots that serve it on every host. A project whose own structure already says what each part is for can compute its needs from that structure in its own code, and keep the experience beside the part that serves it.

`nixosModules.needs` and `homeManagerModules.needs` declare the option, and the workarounds module brings it along; outside the module system, a root `needs.nix` holds the same entries. `playbook-roots` lists every root no need explains: every host's and Home Manager user's services, programs, units, containers and packages from evaluation, and in code what the dead-code tool reports for Python, Go and JavaScript (other languages' map tools are run by hand). `playbook-roots added` lists the roots a change adds and the needs it leaves without a root; it is a report for the person, so the pipeline's review raises each one as an ask-user finding. `playbook-verify` drives a need's experience when a change touches what serves it.

### Pull requests

Each template's dev shell carries `project` from the project's own playbook lock, so the command always matches what that project's `AGENTS.md` tells the agent; a copy installed system-wide is only needed for `project init` and `project new` outside a project.

`project start feat/my-change` creates a separate worktree from the latest default branch on `origin`. It leaves your main checkout alone. In the new worktree, commit the change and run `project ship "what the user asked for"`, or `project ship --intent-file <path>` when the intent runs to a paragraph: the request in the user's words plus the decisions made along the way, so the review can tell a choice from a mistake. When the wait for a run expires, which is not a failure, `project ship` with no arguments reattaches to it. No Mistakes owns the pull request and its review: the checks, decision prompts and PR creation; the command doesn't approve anything for you.

After reviewing the pull request, a maintainer can run `project finish <PR-number> <full-reviewed-head-SHA>`. If the PR changes after review, the merge is refused. GitHub deletes the remote branch when automatic branch deletion is enabled. `project status` prints the PR's head SHA, the commits on the PR that your local branch lacks (such as the ones No Mistakes pushed) and the exact `finish` command for that head. Once merged, `finish` removes the matching local worktree and its branch only if the branch is contained in the merged head and Git can remove the worktree without forcing, then fast-forwards the primary checkout when it is on the default branch; whatever it leaves, it says why. `project ship` brings in the commits No Mistakes pushed to the branch and puts yours on top, and after each run it pulls in whatever the pipeline pushed, so the working copy keeps up without a separate sync; it stops, leaving the branch as it was, only when your commits conflict with the pipeline's.

See [Enable the shared PR gate](./updates/2026-12-04-pr-workflow.md) to set up a new or existing GitHub repository. It is a one-time opt-in, not something `project init` does with your GitHub account.

[Update flake inputs every week](./updates/2026-12-06-update-workflow.md) adds the same kind of opt-in for a weekly update pull request: `project update-workflow <sha>` prints the caller. When the project's check fails on the new lock, the pull request opens as a draft that names the failed builds.

## How to use the templates

Once your preferred template has been initialized, you can use the provided shell in two ways:

1. If you have [`nix-direnv`][nix-direnv] installed, you can initialize the environment by running `direnv allow`.
2. If you don't have `nix-direnv` installed, you can run `nix develop` to open up the Nix-defined shell.

## Available templates

| Language/framework/tool | Template                        |
| :---------------------- | :------------------------------ |
| [Astro]                 | [`astro`](./src/astro/)          |
| [Bun]                   | [`bun`](./src/bun/)              |
| [Elixir]                | [`elixir`](./src/elixir/)        |
| Empty (change at will)  | [`empty`](./src/empty/)          |
| [Go]                    | [`go`](./src/go/)                |
| [Nix]                   | [`nix`](./src/nix/)              |
| [Next.js]               | [`nextjs`](./src/nextjs/)        |
| [NixOS] VPS             | [`nixos-vps`](./src/nixos-vps/)  |
| [Node.js][node]         | [`node`](./src/node/)            |
| [Python]                | [`python`](./src/python/)        |
| Shell                   | [`shell`](./src/shell/)          |

## Template contents

The sections below list what each template includes. In all cases, you're free to add and remove packages as you see fit; the templates are just boilerplate.

### [`astro`](./src/astro/)

- [Node.js][node]
- [pnpm]
- [Yarn]
- [git]
- `astro-init` bootstraps Astro with [Tailwind CSS](https://tailwindcss.com) and the Typography plugin
- [systomic] design-system rules through ESLint (`.astro` markup included) and Stylelint in `npm run lint`
- `astro-init` installs the [hallmark] design skill with `npx skills add`; update it with `npx skills update`

### [`bun`](./src/bun/)

- [bun]
- [Biome] (`biome lint`, configured in `biome.json`) in the No Mistakes lint (`nix run .#lint`)

### [Empty](./src/empty/)

A dev template that's fully customizable.

### [`elixir`](./src/elixir/)

- [Elixir] 1.17
- [Erlang]/OTP 27 (BEAM)
- Standard Elixir tools ([mix], [IEx], [rebar3], and others)
- [git] (for fetching Mix dependencies)
- [Node.js][node] 22 (for Phoenix assets)
- [Gigalixir] (Linux only)
- [inotify-tools] (Linux only)
- [libnotify] (Linux only)
- [terminal-notifier] (macOS only)
- [Credo] (`mix credo --strict`, configured in `.credo.exs`) in the No Mistakes lint (`nix run .#lint`), once the project adds it to its Mix dependencies

### [`go`](./src/go/)

- [Go]
- Standard Go tools ([goimports], [godoc], and others)
- [golangci-lint] (`golangci-lint run`, configured in `.golangci.yml`) in the No Mistakes lint (`nix run .#lint`)

### [`nix`](./src/nix/)

- [Cachix]
- [dhall-to-nix]
- [lorri]
- [niv]
- [nixfmt]
- [statix]
- [vulnix]

### [`nextjs`](./src/nextjs/)

- [Node.js][node]
- [pnpm]
- [Yarn]
- [git]
- `nextjs-init` bootstraps Next.js with TypeScript, Tailwind CSS, ESLint, Prettier, Husky, and lint-staged
- [systomic] design-system rules through Oxlint and Stylelint in `npm run lint`
- Agent guidance via `AGENTS.md` and `CLAUDE.md`, pointing at the version-matched docs bundled with the installed Next.js
- `nextjs-init` installs the current Next.js skills from [vercel/next.js][nextjs-skills] and the [hallmark] design skill with `npx skills add`; update them with `npx skills update`

### [`nixos-vps`](./src/nixos-vps/)

NixOS servers on a provider's NixOS image, deployed over SSH from this machine.

- `vps-add-host <name> root@<ip>` reads the server's hardware configuration and SSH host key, and creates its host directory and [sops] secrets file
- `vps-deploy <name> <user>@<address> [build-host]` builds and switches the server with `nixos-rebuild`
- `vps-tunnel <name>` creates the server's [Cloudflare Tunnel][cloudflared], stores its credentials and routes DNS for every hostname in `vps.cloudflared.ingress`
- `vps-tailscale <name> <user>@<address>` logs the server into [Tailscale] once, with no auth key to store
- `vps.*` options for an SSH-key-only admin account, closing every public port behind Tailscale, and [nginx] with Let's Encrypt
- A guide in [`src/nixos-vps/README.md`](./src/nixos-vps/README.md) for deploying, services, secrets and trusted builds

### [`node`](./src/node/)

- [Node.js][node]
- [npm]
- [pnpm]
- [Yarn]
- [Biome] (`biome lint`, configured in `biome.json`) in the No Mistakes lint (`nix run .#lint`)

### [`python`](./src/python/)

- [Python]
- [pip]
- [Ruff] (`ruff check`, configured in `ruff.toml`) in the No Mistakes lint (`nix run .#lint`)

### [`shell`](./src/shell/)

- [shellcheck] over `*.sh` and `*.bash` files (configured in `.shellcheckrc`) in the No Mistakes lint (`nix run .#lint`)

## License

This project is licensed under the [Mozilla Public License 2.0](./LICENSE).

[bun]: https://bun.sh
[cachix]: https://cachix.org
[dhall-to-nix]: https://github.com/dhall-lang/dhall-haskell/tree/master/dhall-nix
[elixir]: https://elixir-lang.org
[erlang]: https://www.erlang.org
[gigalixir]: https://gigalixir.com
[git]: https://git-scm.com
[go]: https://go.dev
[godoc]: https://pkg.go.dev/golang.org/x/tools/cmd/godoc
[goimports]: https://pkg.go.dev/golang.org/x/tools/cmd/goimports
[golangci-lint]: https://github.com/golangci/golangci-lint
[iex]: https://hexdocs.pm/iex/IEx.html
[inotify-tools]: https://github.com/inotify-tools/inotify-tools
[libnotify]: https://gnome.pages.gitlab.gnome.org/libnotify/
[lorri]: https://github.com/target/lorri
[mix]: https://elixir-lang.org/getting-started/mix-otp/introduction-to-mix.html
[niv]: https://github.com/nmattia/niv
[nix]: https://nixos.org
[nixfmt]: https://github.com/serokell/nixfmt
[astro]: https://astro.build
[biome]: https://biomejs.dev
[credo]: https://github.com/rrrene/credo
[ruff]: https://docs.astral.sh/ruff/
[nix-direnv]: https://github.com/nix-community/nix-direnv
[nixos]: https://nixos.org
[cloudflared]: https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/
[nginx]: https://nginx.org
[sops]: https://github.com/getsops/sops
[tailscale]: https://tailscale.com
[next.js]: https://nextjs.org
[systomic]: https://systomic.dev
[node]: https://nodejs.org
[npm]: https://npmjs.org
[pip]: https://pypi.org/project/pip
[pnpm]: https://pnpm.io
[python]: https://python.org
[rebar3]: https://rebar3.org
[shellcheck]: https://shellcheck.net
[statix]: https://github.com/nerdypepper/statix
[terminal-notifier]: https://github.com/julienXX/terminal-notifier
[hallmark]: https://github.com/Nutlope/hallmark
[nextjs-skills]: https://github.com/vercel/next.js/tree/canary/skills
[vulnix]: https://github.com/flyingcircusio/vulnix
[yarn]: https://yarnpkg.com
