# Agent instructions

This project started from the playbook `nixos-vps` template: NixOS servers on a provider's NixOS image, deployed over SSH.

## Layout

- `modules/` holds what every server gets, behind `vps.*` options: the admin account and SSH hardening, Tailscale, Cloudflare Tunnel, and nginx with Let's Encrypt.
- `hosts/<name>/` is one server. Each directory becomes `nixosConfigurations.<name>`; `hardware.nix` and `provider.nix` come from the provider's image.
- `secrets/<name>.yaml` is that server's sops file, encrypted for the person's age key and the server's SSH host key, as listed in `.sops.yaml`.
- Every `.nix` file in `hosts/<name>/` is part of that server; `vps-tunnel` writes `cloudflared.nix` there.
- Add an application as a module under `modules/` with its own `vps.*` enable option, or in a host's `default.nix` when only that server runs it.
- Publish a site by adding its hostname to `vps.cloudflared.ingress` and asking the person to run `vps-tunnel <name>`, which needs their Cloudflare login; serve it from nginx through `vps.web.sites` only when it must not go through Cloudflare.

## Checks

- `nix flake check` also builds every host, so a module's assertions refuse a server that would lock its admin out.

## Secrets

Secret values live only in `secrets/<name>.yaml`; Nix names them with `sops.secrets.<key>` and reads them from `config.sops.secrets.<key>.path` at runtime.
Never write a secret value into a Nix file, a container `environment`, or a commit.
Cloudflare Tunnel reads `cloudflared-credentials`, which `vps-tunnel` writes; Tailscale keeps its login on the server and needs no secret.
`README.md` shows how a service reads a secret and how to rotate one.

## Playbook

Before your first edit in a session, run `nix run --inputs-from . playbook#playbook-agents -- show` and follow its output.
