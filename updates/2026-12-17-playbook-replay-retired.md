# `playbook-replay` is retired

The local session reader is gone: `packages.<system>.playbook-replay` and `checks.<system>.replay` no longer exist, so a lock-only update fails evaluation in any project that still names either one. The hint rules it once fed now earn an error or retire on how often they fire on agent-written code; harness traces stay queryable through the settled `langfuse` integration.

## Apply it

1. Remove `playbook-replay` from the dev shell's packages in `flake.nix`. A project on `playbook-tools` needs nothing: it never carried the package.
2. Remove the replay check from the lint command, in `.no-mistakes.yaml` and anywhere else it is built by name:

   ```sh
   # before
   nix build --no-link .#checks.x86_64-linux.replay
   ```

3. Run `nix flake check` and `playbook-doctor`.

## What changes for the project

- Agent sessions are no longer replayed through the rules locally. A rule still in trial ships as a hint until evidence from agent-written code earns it an error.
- Nothing else moves with the lock for this retirement: no rule, instruction or tool a project runs changes.
