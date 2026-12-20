# Agent instructions

This project started from the playbook `nix` template.

## Map and needs

The code is the map: `deadnix` lists unused bindings, and `nix why-depends` and `nix-tree` show why one package pulls in another.
A root is what nothing in the project uses because its user is outside it, such as a command a person runs or an entry point another program calls.
Run these tools by hand: `playbook-roots` reports code only for Python, Go and JavaScript, and NixOS hosts from evaluation.
Declare a need in `needs.nix` only where someone outside the project relies on a root and the reason is not obvious: `<name> = { experience = "What its user sees, hears or does."; servedBy = [ "<the name playbook-roots shows>" ]; };`.
Verify drives a need's experience when a change touches what serves it, and a workaround that protects one names it in `keeps`.

## Done

Do not evaluate or build outputs yourself to check your work: the turn check reports untracked `.nix` files when your turn ends, and `nix flake check` and every changed output's build run in the No Mistakes pipeline.

Temporary workarounds are declared in `workarounds.nix` with a reason, upstream, reviewBy, breaks, undo and files; `nix flake check` warns with the removal steps once one is obsolete, past its review date or its probe stops reproducing.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
