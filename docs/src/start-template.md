# Start a project from a template

Each template copies a Nix flake dev shell, the playbook tools from the lock and a starter agent file into a new project. The template chooses the language toolchain; the playbook lock supplies the checks and shared skills.

```mermaid
flowchart LR
  you(["You"]) -->|"pick a template identifier"| reg["Template registry<br/>12 templates"]
  reg -->|"copies a directory verbatim"| proj["New project<br/>flake, agent file, pipeline"]
  proj -->|"first dev shell runs playbook-open"| open["playbook-open<br/>links skills, names languages, writes baseline"]
  open -->|"writes checks/playbook.yml"| proj
  proj -->|"nix flake check"| checks["playbook-lint<br/>formatting check"]
  proj -->|"agent turn ends"| turn["turn-check<br/>formats, evaluates Nix"]
  reg -->|"Astro and Next.js only"| init["astro-init / nextjs-init<br/>scaffold site, install skills"]
  init -->|"fills the new project"| proj
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Template registry | One table maps each identifier to a directory and names the set `nix flake init` can copy. | [Template registry](../../nix/templates.nix) |
| Starter templates | Each directory holds a flake, starter agent file, pipeline config and `.envrc`; ten also hold a pinned lock. Astro and NixOS VPS hold none, so their projects start on current versions. | [Starter templates](../../src/) |
| Dev-shell baseline | The shell carries the playbook tools; its first run links skills and writes the language baseline. | [Playbook tools](../../tools/playbook-tools/) · [Open hook](../../tools/playbook-open/) · [Playbook lint](../../tools/playbook-lint/) |
| Site initializers | Astro and Next.js add an init command that scaffolds the site and installs extra skills without overwriting existing files. | [Astro template](../../src/astro/) · [Next.js template](../../src/nextjs/) |
| Markdown formatter | Every dev shell carries Prettier from the playbook lock for on-demand Markdown formatting; nothing invokes it automatically. | [Prettier](../../vendor/prettier/default.nix) |

## Template registry and baseline

Choosing an identifier copies one directory verbatim; every template starts with the same playbook wiring.

- **What goes in:** a template identifier, or no identifier for the default `empty` template.
- **What comes out:** a project with a language toolchain, a flake check for playbook lint and formatting, an end-of-turn check package and a pipeline config.
- **Who uses it:** `nix flake init` and `nix flake new`, plus `project init` and `project new` from the dev shell.
- **What you can change:** the registry entry and directory contents; existing template agent files are project instructions and stay as they are.

## Language-specific setup

Language templates differ where the toolchain needs its own linter, formatter or scaffold.

- **Python, Go, Elixir and Shell:** each shell carries its language toolchain; Python, Go and Shell package their linter, while Elixir runs Credo from project dependencies; pipeline lint runs playbook checks then language lint.
- **Node and Bun:** Biome supplies the linter and formatter; both share the same TypeScript checks.
- **Astro and Next.js:** the init command generates the site, lint config and design checks; Astro also builds Markdown copies, `llms.txt`, a sitemap and a robots policy.
- **API:** the OpenAPI contract generates the Go server and TypeScript client in Nix builds, and generated code stays git-ignored. Its NixOS module declares a hardened systemd unit, and a VM check calls `/health`.
- **Nix and NixOS VPS:** Nix gets map and dead-code tools; the VPS template adds server modules, deploy scripts and checked `systemd-nix` units for services of its own.
