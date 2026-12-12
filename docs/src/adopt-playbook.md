# Adopt the playbook checks

Adopt the playbook in an existing project. The first dev shell writes the baseline, and the editor shows its rules.

## Take the baseline

1. Open the dev shell once in the adopted project.
2. Commit `checks/playbook.yml` when it appears.
3. Run `nix flake check` to run the baseline with your rules in `checks/rules`.

No rule copy lives in your repository. The language server shows the locked rules while you edit.

So far [`astro`](../../src/astro/) and [`nixos-vps`](../../src/nixos-vps/) carry the playbook. Each rule origin lives in [`lessons/`](../../lessons/).

## Hear from the checks in your editor

1. Import `homeManagerModules.default` once in your system configuration.
2. Set `programs.playbook.enable` to `true`.
3. Change a `.nix` file or `flake.lock`, then end the agent turn.

The harness runs `nix run .#turn-check`. It reports untracked `.nix` files and hosts that no longer evaluate.

```nix
{
  imports = [ inputs.dev-templates.homeManagerModules.default ];
  programs.playbook.enable = true;
}
```

## Declare a temporary workaround

1. Import `nixosModules.workarounds` or `homeManagerModules.workarounds`.
2. Declare the entry beside the code it changes.
3. Give its review date and its removal steps.

Every build warns while the entry is obsolete or past review.

## Record why a root exists

1. Record the outside experience as a need with `playbook.needs`.
2. Run `playbook-roots` to list every root no need explains.
3. Run `playbook-verify` when a change touches what serves a need.

## Changing it

| To change | File |
| --- | --- |
| Starter rules | [checks/rules](../../checks/rules/) |
| Rule origins | [lessons/](../../lessons/) |
| Workaround options | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Need options | [nix/needs.nix](../../nix/needs.nix) |
