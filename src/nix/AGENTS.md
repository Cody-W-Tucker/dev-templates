# Agent instructions

This project started from the playbook `nix` template.

## Map and needs

The code is the map: `deadnix` lists unused bindings, and `nix why-depends` and `nix-tree` show why one package pulls in another.
Run these tools by hand: `playbook-roots` reports code only for Python, Go and JavaScript, and NixOS hosts from evaluation.

## Done

Do not evaluate or build outputs yourself to check your work: the turn check reports untracked `.nix` files when your turn ends, and `nix flake check` and every changed output's build run in the No Mistakes pipeline.
When you start a change for the person: run nothing before `project ship`: this project has no format command, and its lint command is `nix flake check`, which the pipeline runs.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
