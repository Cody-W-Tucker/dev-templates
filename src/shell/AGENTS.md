# Agent instructions

This project started from the playbook `shell` template.

## Map and needs

The code is the map: `git grep` and the language server's references show what calls what.
Run these tools by hand: `playbook-roots` reports code only for Python, Go and JavaScript, and NixOS hosts from evaluation.

## Done

A change is done when `nix flake check` and `shellcheck` on every changed script pass.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
