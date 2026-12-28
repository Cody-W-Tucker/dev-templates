# Adopt and update the playbook

Adoption wires an existing repository onto the locked playbook baseline once. After that, updating `flake.lock` delivers new rules, shared agent instructions and tools together.

## What changes in your project

Your project gains a committed `checks/playbook.yml` listing its adopted languages, and your dev shell carries the playbook tools together. Your root `AGENTS.md` points at the locked shared instructions instead of carrying a copy.

No copy of a playbook rule lives in your repository. Shared rules run directly from your locked version, show diagnostics in your editor while you work, and gate pull requests alongside your own domain rules in `checks/rules/`.

If a local rule shadows a playbook rule's identifier, lint refuses it. Upstream a shared change instead of forking the rule locally. A rule only your project needs keeps its own identifier and stays.

During adoption, the bootstrap accounts for existing code comments so lasting reasons move into decision records or clearer structure instead of lingering as prose. It also matches playbook lessons to your project's languages and surfaces any user-facing behavior that lacks live verification.

A repository can also run playbook tools without adding the flake input, which always uses the newest published version instead of a pinned lock.

## Switching a rule off

You can disable any shared rule in `checks/playbook.yml` with a recorded reason. Review checks that each reason still holds for your project.

## Upgrading to a newer playbook

For most updates, moving the `playbook` flake lock is the whole upgrade: new rules, skills, tools and shared instructions arrive together. When a newer release reports new findings or requires a one-time edit, the update workflow walks through resolving them and reconciling any switched-off rules. In TypeScript projects, a non-failing hint now flags a direct cast of parsed JSON or a response body to a type, and asks for a schema or type guard where the data enters.

When a repository uses GitHub, the doctor also verifies live branch protection. If GitHub is unreachable, protection reports as unverified rather than adopted, so you repeat the check once access returns. The doctor reports only what needs attention and counts the checks that passed in its summary.

## How it's built

- [Shared ast-grep rules](../../checks/rules/)
- [Bootstrap and update skills](../../skills/playbook-bootstrap/)
- [Doctor check](../../tools/playbook-doctor/doctor.sh)
- [Comment and lesson-fit tools](../../tools/playbook-comments/)
- [Playbook tool bundle](../../tools/playbook-tools/default.nix)
- [Shared agent instructions](../../starter/agents/)
