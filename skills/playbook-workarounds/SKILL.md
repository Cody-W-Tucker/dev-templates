---
name: playbook-workarounds
description: Use when you pin a version, patch a package, permit an insecure package, force an option or otherwise work around something broken upstream in any flake project, or when a build warns that a playbook workaround is obsolete or past its review date.
disable-model-invocation: false
---

# Dated workarounds

In a project that imports the playbook's `nixosModules.workarounds` or `homeManagerModules.workarounds`, every temporary workaround declares a `playbook.workarounds.<name>` entry beside the code it changes, and every build warns once the entry is obsolete or past its review date.
The entry is the reminder; nothing else records the workaround in the source.

## The entry

```nix
playbook.workarounds.<name> = {
  reason = "What is broken upstream, and the binding or option the workaround sits on.";
  upstream = "https://github.com/<owner>/<repo>/issues/<n>";
  reviewBy = "YYYY-MM-DD";
  breaks = "What goes wrong without it, as the person or consumer meets it.";
  undo = "The exact edit that removes it, naming what to delete or restore in which file.";
  files = [ "<other files it changes>" ];
  keeps = "<the need it protects>";
  obsolete = <predicate>;
  probe = <optional program>;
};
```

- **`reason`**: what is broken, and the binding or option the workaround changes.
- **`upstream`**: the issue, pull request or commit that tracks the fix.
- **`reviewBy`**: a concrete date, never "when upstream fixes it". Builds warn once `playbook.today`, the project's last commit date, reaches it.
- **`breaks`**: what goes wrong without the workaround, in the terms of whoever meets it. This marks the spot as unnatural on purpose, and it is what a probe reproduces.
- **`undo`**: the exact edit that removes the workaround, naming what to delete or restore in which file. Every warning repeats it, so write it for someone who has not seen the workaround.
- **`files`**: files the workaround changes besides the one that declares the entry, such as a script or a source file in another language.
- **`keeps`**: the `playbook.needs` entry the workaround protects, the experience someone relies on that would break without it. The removal steps then drive that need instead of a scenario nobody named, and a build warns while the need is undeclared. Leave it unset when what breaks is not something a person or program outside the project relies on.
- **`obsolete`**: true once the workaround is no longer needed; builds then warn to remove it before the review date. Leave it at the default `false` only when no reliable signal exists, and say why in `reason`.

Names are unique per host and per user, so two copies of one workaround get two names.
Record the investigation behind a workaround where the project keeps its decisions, not in a comment.

## What needs an entry

Needs one: `permittedInsecurePackages` entries, version pins, temporary `mkForce` overrides, patches awaiting upstream, fallback packages.

Needs none: permanent configuration, such as standard service options, feature-based package selection, module imports, `stateVersion` and networking.

## Where to read next

| When | Read |
| --- | --- |
| Writing `obsolete` | [predicates](./references/predicates.md) |
| The breakage reproduces in a build sandbox | [probes](./references/probes.md) |
| The project does not import the workarounds module | [outside the module system](./references/flake.md) |

## When a build warns

- **Obsolete, or its probe fails because the breakage no longer reproduces:** the warning names the files, what breaks without it and the removal steps. Do them, delete the entry, then drive the need it `keeps`, or the scenario that broke when it keeps none, and record that its user still has it.
- **Past its review date:** read the upstream link. Remove the workaround if it is fixed; otherwise set a new `reviewBy` and add what you learned to `reason`.

## Before you commit a workaround

- The entry sits in the same module as the workaround.
- `reason` names the binding or option; `upstream`, `reviewBy`, `breaks` and `undo` are set, and `files` lists every other file it changes.
- `obsolete` is a consumer-scoped predicate where a reliable signal exists, and it evaluates to `false` today on every host or user that has the workaround.
