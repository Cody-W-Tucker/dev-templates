# Agent instructions

This project started from the playbook `node` template.

## Map and needs

The code is the map: `npx knip` lists files, exports and dependencies nothing uses; add it to `devDependencies` so `playbook-roots` runs it.

## Done

A change is done when `nix flake check` passes and the change has been used the way its user meets it.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
