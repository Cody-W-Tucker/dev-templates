# Agent instructions

This project started from the playbook `api` template: an HTTP API described by OpenAPI, served by Go and run by systemd.

## Layout

- `api/openapi.yaml` is the contract. Change it first; the server's types and routes come from it.
- `nix run .#generate` writes them to `internal/api/`, which git ignores. Run it after a fresh clone and after every contract change, and never edit its output. Nix builds generate their own copy.
- `main.go` implements `api.StrictServerInterface`. The generated code parses requests but does not enforce limits such as `maxLength`, so check them in the handler.
- `service.nix` is the NixOS module, `services.<name>`. It declares the unit with systemd.nix, which refuses a misspelled or invalid setting when the host evaluates.
- `nix build .#client` writes TypeScript types for callers that use `openapi-fetch`.

## Starting a new API

Set `name` in `flake.nix`; the package, the unit and `services.<name>` follow it. Set `title` in `api/openapi.yaml`, then replace the greeting with the API's own operations. Keep `/health`: the service check calls it.

After a change to `go.mod`, set `vendorHash` in `flake.nix` to `lib.fakeHash`, build, and copy in the hash Nix reports.

## Running it on a host

The host's flake takes this project as an input, adds `inputs.<input>.nixosModules.default` to its modules and sets `services.<name>.enable = true`. The server listens on `127.0.0.1` and has no authentication, so add that before publishing it through a proxy or tunnel. Give each API on a host its own `port`, and pass secrets through `environmentFile`, never in Nix.

The service runs as a temporary user in a sandbox, with `/var/lib/<name>` (`$STATE_DIRECTORY`) as its only lasting storage. Loosen a setting in `service.nix` only when the server needs it.

## Changing the contract

`nix run .#api-breaking` compares the contract with the one on the default branch and fails when existing callers would break. Prefer adding a field or a path. When the person agrees to a break, add its message to `api/breaking-allowed.txt`.

## Map and needs

The code is the map: `deadcode ./...` lists functions nothing reaches from `main`, and `callgraph` and `digraph` from `gotools` trace the rest.

## Done

A change is done when `nix flake check`, `nix run .#lint` and `nix run .#api-breaking` pass and the changed operation has been called on a running server (`nix run`).

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output as part of this file.
It says how a change is delivered, what the checks expect, where decisions go and how work is reported.
Do not copy its text here: it comes from the playbook version this project runs, so an update brings the new text with it.
Where this file says something different about this project, this file wins.
