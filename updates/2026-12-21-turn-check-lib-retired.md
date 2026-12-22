# `lib.turnCheck` is retired

The composition helper is gone: `lib.turnCheck` no longer exists, so a lock-only update fails evaluation in any project whose `flake.nix` still calls it. The playbook's own turn check stays available as `playbook-turn-check`.

## Apply it

Use `inputs.playbook.packages.${system}.playbook-turn-check` for `packages.turn-check` and expose any compile step as its own package instead of passing it as a step to `lib.turnCheck`.
