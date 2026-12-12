# Adopt the playbook checks

Adoption adds the locked starter rules to an existing project. Your own rules stay in `checks/rules`.

## What changes in your project

A `checks/playbook.yml` file appears in your project after the first dev shell. It names the adopted languages. You commit it.

No rule copy lives in your repository. The rules run from the locked playbook. Your editor shows them while you edit. `nix flake check` runs them with your rules.

So far [`astro`](../../src/astro/) and [`nixos-vps`](../../src/nixos-vps/) carry the playbook. Each rule origin lives in [`lessons/`](../../lessons/).

## Which findings need a decision

The turn check reports untracked `.nix` files and hosts that no longer evaluate. You see its report at the end of the agent turn.

A workaround warning names its removal steps and the affected files. It stays visible while the entry is obsolete or past review. You decide when removal is safe.

A new root without a need reaches you as a review question. You decide whether the root serves an experience worth recording.

## Which offers you can decline

Each finding above accepts a decline. You switch a rule off with its reason in `checks/playbook.yml`. You keep a workaround past review by moving its review date. You leave a root unexplained by accepting the review question.

Declined items stay recorded. The checks stop asking until the evidence changes.

## Changing it

| To change | File |
| --- | --- |
| Starter rules | [checks/rules](../../checks/rules/) |
| Rule origins | [lessons/](../../lessons/) |
| Workaround options | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Need options | [nix/needs.nix](../../nix/needs.nix) |
