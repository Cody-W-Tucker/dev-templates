# Needs are named by where their roots are declared

A need no longer has to list its roots. A need named by a root's location serves every root declared there and below it: `paperless/scanner` serves what the module labelled `nixos@paperless/scanner` turns on, and `paperless` covers its parts too. A need may name its whole in `partOf`, and `playbook-roots needs [NAME]` prints the needs as a tree with their experiences and roots. In a Den configuration, `lib.denNeeds` builds every need from the aspects that carry `meta.need`, so each aspect states its experience once, beside its code.

## Apply it

1. In a Den configuration, set `playbook.needs = inputs.playbook.lib.denNeeds host;` in a `nixos` module every host includes, such as the one that imports `nixosModules.workarounds`.
2. Replace each `playbook.needs.<name>` block with `den.aspects.<aspect>.meta.need = "<experience>";` on the aspect that declares its roots, keeping `servedBy` only for roots declared elsewhere, such as in a file the aspect imports.
3. Where a need is part of a larger one the aspect tree does not show, give it `partOf`.
4. Run `playbook-roots needs` and check that every non-obvious root sits under the need that explains it, then run `playbook-doctor`.
