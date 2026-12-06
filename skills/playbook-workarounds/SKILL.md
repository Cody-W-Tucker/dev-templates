---
name: playbook-workarounds
description: Use when you pin a version, patch a package, permit an insecure package, force an option or otherwise work around something broken upstream in a Nix project, or when a build warns that a playbook workaround is obsolete or past its review date.
disable-model-invocation: false
---

# Dated workarounds

A workaround outlives its cause unless something says when to look again.
In a project that imports the playbook's `nixosModules.workarounds` or `homeManagerModules.workarounds`, every temporary workaround declares a `playbook.workarounds.<name>` entry beside the code it changes, and every build warns once the entry is obsolete or past its review date.
The entry is the reminder; nothing else records the workaround in the source.

## The entry

```nix
playbook.workarounds.<name> = {
  reason = "What is broken upstream, and the binding or option the workaround sits on.";
  upstream = "https://github.com/<owner>/<repo>/issues/<n>";
  reviewBy = "YYYY-MM-DD";
  breaks = "What goes wrong without it, as the person or consumer meets it.";
  obsolete = <predicate>;
  probe = <optional probe>;
};
```

- **`reason`**: what is broken, and the binding or option the workaround changes.
- **`upstream`**: the issue, pull request or commit that tracks the fix.
- **`reviewBy`**: a concrete date, never "when upstream fixes it". Builds warn once `playbook.today`, the project's last commit date, reaches it.
- **`breaks`**: what goes wrong without the workaround, in the terms of whoever meets it. This marks the spot as unnatural on purpose, and it is what a probe reproduces.
- **`obsolete`**: true once the workaround is no longer needed; builds then warn to remove it before the review date. Leave it at the default `false` only when no reliable signal exists, and say why in `reason`.

Names are unique per host and per user, so two copies of one workaround get two names.
Record the investigation behind a workaround where the project keeps its decisions, not in a comment.

## What needs an entry

Needs one: `permittedInsecurePackages` entries, version pins, temporary `mkForce` overrides, patches awaiting upstream, fallback packages.

Needs none: permanent configuration, such as standard service options, feature-based package selection, module imports, `stateVersion` and networking.

## The predicate

A predicate observes what the consumer actually selected, never a generic `pkgs.<name>.version`: a generic package does not prove the consumer uses that derivation.
The one exception is a workaround that replaces a package: there the signal is the package it replaces, the one the consumer would get without the workaround, never the replacement the consumer now runs, which is new enough by construction.
Read the consumer's own inputs or output: the upstream derivation you override, the service's package option, its `nativeBuildInputs`, the generated unit text, or the flake input the host actually uses.
A disabled consumer must not make `obsolete` true, because its dependencies cannot be observed.

Do not read a fetched source during evaluation (`builtins.readFile "${src}/..."`); that is import-from-derivation.
When a patch uses `--replace-fail`, the build already fails once the patched text disappears; say so in `reason`.

### Version threshold

The consumer runs unstable because of this workaround, so the predicate reads the stable package it replaces.

```nix
playbook.workarounds.mealie-unstable = {
  reason = "Stable ships Mealie ${pkgs.mealie.version}, but the database was migrated by 3.22.0, so services.mealie.package tracks unstable.";
  upstream = "https://github.com/NixOS/nixpkgs/commits/master/pkgs/by-name/me/mealie";
  reviewBy = "2027-02-27";
  obsolete = lib.versionAtLeast pkgs.mealie.version "3.22.0";
};
```

### The upstream derivation

```nix
playbook.workarounds.ai-usagebar-sqlite = {
  reason = "ai-usagebar's package omits SQLite, so the override adds it to buildInputs.";
  upstream = "https://github.com/akitaonrails/ai-usagebar/blob/main/nix/package.nix";
  reviewBy = "2027-02-27";
  obsolete = lib.any (dep: lib.getName dep == "sqlite") (upstreamAiUsagebar.buildInputs or [ ]);
};
```

### An insecure-package exception

```nix
playbook.workarounds.karakeep-pnpm = {
  reason = "Karakeep builds with pnpm-9.15.9, so it is in permittedInsecurePackages.";
  upstream = "https://github.com/karakeep-app/karakeep/issues/<n>";
  reviewBy = "2027-01-15";
  obsolete =
    config.services.karakeep.enable
    && !builtins.any (dep: (dep.name or "") == "pnpm-9.15.9") (
      config.services.karakeep.package.nativeBuildInputs or [ ]
    );
};
```

## The probe

A workaround is the one place a test belongs: it answers whether the workaround is still needed.
A probe reproduces `breaks` without the workaround and builds only while it still breaks:

```nix
probe = inputs.playbook.lib.workaroundProbe {
  inherit pkgs;
  name = "<name>";
  breaks = "<the same text as breaks>";
  reproduce = <package or script that exits 0 while it still breaks, 1 once it no longer does>;
};
```

Any other exit status means the probe itself failed and says so, rather than reporting the fix.
`checks = forEachSupportedSystem ({ ... }: { ... } // inputs.playbook.lib.workaroundProbes self.nixosConfigurations);` merges every host's and user's probes into each system's checks, so `nix flake check` fails the day upstream fixes it.
Add a probe when the breakage can be reproduced in a build sandbox without the running system; otherwise `obsolete` and `reviewBy` carry it.

## Outside the module system

For a single value in a flake that has no module system, wrap it:

```nix
inputs.playbook.lib.workaround {
  name = "<name>";
  reason = "...";
  upstream = "...";
  reviewBy = "YYYY-MM-DD";
  today = self.lastModifiedDate;
} value
```

## When a build warns

- **Obsolete, or its probe fails because the breakage no longer reproduces:** remove the workaround and its entry together, then check the consumer still builds.
- **Past its review date:** read the upstream link. Remove the workaround if it is fixed; otherwise set a new `reviewBy` and add what you learned to `reason`.

## Before you commit a workaround

- The entry sits in the same module as the workaround.
- `reason` names the binding or option; `upstream`, `reviewBy` and `breaks` are set.
- `obsolete` is a consumer-scoped predicate where a reliable signal exists, and it evaluates to `false` today on every host or user that has the workaround.
