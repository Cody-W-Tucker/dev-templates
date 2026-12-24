# Adopt the playbook checks

Adoption wires an existing repository onto the locked playbook baseline once. After that, updating `flake.lock` delivers new rules, shared agent instructions and tools together.

## What changes in your project

Your project gains a committed `checks/playbook.yml` listing its adopted languages, and your dev shell carries the playbook tools together. Your root `AGENTS.md` points at the locked shared instructions instead of copying them.

No copy of a playbook rule lives in your repository. Shared rules run directly from your locked version, show diagnostics in your editor while you work, and gate pull requests alongside your own domain rules in `checks/rules/`.

If a local rule shadows a playbook rule's identifier, lint refuses it. Upstream a shared fix instead of forking the rule locally. A rule only your project needs keeps its own identifier and stays.

Across supported coding harnesses, Ratchet evaluates commands or tool calls against rules compiled from your project guidance, blocking forbidden actions or holding them for your approval. Lint also checks agent guidance files for conflicts, stale references and unchecked claims, and hints against adding redundant automated test suites in Python and JavaScript-family projects.

A repository can also run playbook tools without adding the flake input, which always uses the newest published version instead of a pinned lock.

## Findings that ask for your decision

Some reports are choices rather than automatic fixes:

- **End-of-turn checks:** After an agent finishes a turn, you see any untracked `.nix` files or NixOS hosts that stopped evaluating.
- **Workarounds:** Dated workarounds stay quiet until they pass review or an upstream fix lands, then warn with removal steps so you decide when cleanup is safe.
- **Unexplained roots:** New external entry points without a recorded user-facing need arrive as review questions asking whether the root serves an experience worth keeping.
- **Repository protection:** On GitHub, the doctor reports missing or weakened branch protection. When GitHub is unreachable, protection reports as unverified rather than adopted.

## Offers you can decline

You can switch off any shared rule in `checks/playbook.yml` with a recorded reason, which review checks still holds.

Separately, the doctor offers optional integrations — outside tools that fit your project and are not yet on your dev shell. You take only the ones you want; declining does not silence future offers.

## How it's built

- [Shared ast-grep rules](../../checks/rules/)
- [Playbook tool bundle](../../tools/playbook-tools/default.nix)
- [Adoption bootstrap & doctor](../../tools/playbook-doctor/doctor.sh)
- [Shared agent instructions](../../starter/agents/)
- [Harness & Ratchet hooks](../../nix/home-manager/default.nix)
- [Workarounds & needs modules](../../nix/workarounds.nix)
