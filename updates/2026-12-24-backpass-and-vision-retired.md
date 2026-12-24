# `backpass`, `acpx`, `lavish-axi` and the `vision` skill leave the playbook

The playbook no longer packages `backpass`, `acpx` or `lavish-axi`, and `programs.playbook.skills` no longer carries `vision`. None of them is part of the loop every project runs. A lock-only update fails evaluation in any configuration that still names `packages.<system>.backpass`, `packages.<system>.acpx`, `packages.<system>.lavish-axi` or `programs.playbook.skills.vision`.

## Apply it

1. Remove those package names from `flake.nix`, Home Manager and NixOS configurations.
2. Where a harness configuration still wants the `vision` skill, install it from its upstream repository, `github:kunchenguid/vision` (`skills/vision`), with `acpx` and `lavish-axi` beside it.
3. Run `nix flake check` and `playbook-doctor`.

## What changes for the project

- Enabling `programs.playbook` no longer installs `backpass`.
- Nothing else moves with the lock for this retirement: no rule, instruction or check a project runs changes.
