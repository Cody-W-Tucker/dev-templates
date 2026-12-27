# harness

Read the root `AGENTS.md` first.

- A package belongs here only when it is useful once Home Manager installs it through `nix/home-manager/`. If a project also runs it from its dev shell, checks or `nix run`, keep it in `tools/` or `vendor/`, even when the module uses it too.
- Do not add these packages to `tools/playbook-tools/default.nix`: project shells must not carry them.
- System configurations outside this repository use these packages by name and find `playbook-harness` on `PATH`, so a rename breaks them.
- Follow `tools/AGENTS.md` for recipes and scripts. Shared shell helpers stay in `tools/lib/`.
