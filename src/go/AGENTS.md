# Agent instructions

This project started from the playbook `go` template.

## Map and needs

The code is the map: `deadcode ./...` lists functions nothing reaches from `main`, and `callgraph` and `digraph` from `gotools` trace the rest.
A root is what nothing in the project uses because its user is outside it, such as a command a person runs or an entry point another program calls.
`playbook-roots` lists what nothing calls, minus the `servedBy` names in `needs.nix`: each is dead, so delete it, or a root whose need is undeclared.
Declare a need in `needs.nix` only where someone outside the project relies on a root and the reason is not obvious: `<name> = { experience = "What its user sees, hears or does."; servedBy = [ "<the name playbook-roots shows>" ]; };`.
Verify drives a need's experience when a change touches what serves it, and a workaround that protects one names it in `keeps`.

## Done

A change is done when `nix flake check`, `go vet ./...` and `go test ./...` pass.

Temporary workarounds are declared in `workarounds.nix` with a reason, upstream, reviewBy, breaks, undo and files; `nix flake check` warns with the removal steps once one is obsolete, past its review date or its probe stops reproducing.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
