# updates

This directory holds dated migration notes for playbook releases that require edits in projects beyond moving the `playbook` flake lock.

File names use `YYYY-MM-DD-<slug>.md`. Each note states what changed, who it affects, and the ordered steps to apply it. Notes apply in date order.

A lock update delivers rules, shared instructions, and tools together. A note appears only when a release needs a one-time downstream edit, such as merging pipeline instructions or re-pinning a generated workflow caller.

The `playbook-update` skill tells the agent to apply every note dated after the project's previous playbook revision, in order.

Read [Adopt and update the playbook](../docs/src/adopt-playbook.md) for the update experience.
