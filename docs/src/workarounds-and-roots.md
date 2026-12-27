# Track workarounds and roots

Temporary upstream fixes and forgotten external entry points quietly accumulate debt. Playbook turns both into declared, self-auditing NixOS, Home Manager and flake records.

## Dated workarounds

When you pin an older package, patch around an upstream bug or force an option, you declare a dated workaround entry beside the code it changes. Each entry records why it exists, when to review it, how to undo it and optionally a probe that reproduces the upstream failure.

While the workaround is still needed and before its review date, builds stay completely quiet. Past the review date, every build warns with the affected files and exact removal steps. When a probe stops reproducing the breakage, its check fails with those same steps instead. A review date that is not a real calendar date fails instead of warning later.

```mermaid
flowchart LR
    declare["<b>Declare workaround</b><br/>Reason, review date,<br/>removal steps & optional probe"]
    quiet["<b>Quiet builds</b><br/>No noise while still needed"]
    warn["<b>Build warning</b><br/>Past review date or<br/>upstream fix detected"]
    remove["<b>Clean removal</b><br/>Delete workaround &<br/>verify user experience"]
    declare --> quiet --> warn --> remove
```

## Needs and unexplained roots

A root is an external entry point nothing inside the repository calls — a service a phone reaches, a package a person runs, or an exported command another tool invokes.

You declare a need beside the code that serves it, naming the human experience someone relies on. When a pull request adds an unexplained root, or removes the roots behind an existing need, review raises it as a question. When the flake does not evaluate, the report says so instead of claiming there are no hosts. When a host cannot be compared with the base, the report names it and lists nothing for it. You decide whether the experience is worth keeping or the dead surface should go.

## How it's built

- [Workarounds module and probes](../../nix/workarounds.nix)
- [Workarounds skill](../../skills/playbook-workarounds/)
- [Needs module](../../nix/needs.nix)
- [Roots checker](../../tools/playbook-roots/)
