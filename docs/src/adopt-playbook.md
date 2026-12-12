# Adopt the playbook checks

An adopted template's first dev shell writes `checks/playbook.yml`. It names the languages whose starter rules the project takes.

Commit `checks/playbook.yml`. The rules run from the locked playbook, so no copy lives in your repository. The language server shows them while the agent edits. `nix flake check` runs them with your own rules in `checks/rules`.

So far [`astro`](../../src/astro/) and [`nixos-vps`](../../src/nixos-vps/) have adopted the playbook. Each rule's origin is recorded in [`lessons/`](../../lessons/).

## Hear from the checks in your editor

Enable the harness module once in your system configuration:

```nix
{
  imports = [ inputs.dev-templates.homeManagerModules.default ];
  programs.playbook.enable = true;
}
```

When a turn ends and the project's `.nix` files or `flake.lock` changed since the previous turn, the harness runs the project's `nix run .#turn-check`. It answers only whether the project still evaluates: `.nix` files git does not track, and any host that no longer evaluates. Warnings and builds come from `nix flake check` in the pipeline. In Claude Code, OpenCode and Pi it also shows the project's rules as language server diagnostics while the agent edits. A project without a `turn-check` package or rules gets nothing.

## Declare temporary workarounds

If your NixOS or Home Manager configuration works around something broken upstream, import `nixosModules.workarounds` or `homeManagerModules.workarounds`. Declare each workaround beside the code it changes, with its review date and removal steps. Every build warns once a workaround is obsolete or past review.

## Record why a root exists

If something in your project exists only because someone outside it relies on it, record that experience as a need with `playbook.needs`. `playbook-roots` lists every root no need explains. `playbook-verify` drives a need's experience when a change touches what serves it.
