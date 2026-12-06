# Wire

A check only changes the work when it reaches the agent while it works.
Wiring connects each playbook tool to a place the agent already passes through, and every piece runs the version locked in the project's `playbook` input.

## Run the doctor

```sh
nix run --inputs-from . playbook#playbook-doctor
```

It checks each piece and prints one line per piece: `ok`, `fix` with why the piece matters, or `gap` for something the playbook cannot wire yet.
Fix each `fix` line, then run it again, until it exits 0.
Report every `gap` line as it stands; do not write a workaround for one.

## Making the edits

The doctor says what is missing; this is how to add it to a flake you have not seen before.

- Add the input as `playbook`, with `inputs.nixpkgs.follows = "nixpkgs"`, then run `nix flake lock`.
- Reach the tools as `inputs.playbook.packages.${system}.<name>` inside the project's existing per-system helper; do not add a second one.
- The flake check is a `runCommandLocal` that changes into `${self}` and runs `playbook-lint`, then touches `$out`.
- `playbook-lint` and `playbook-lsp` go in the default dev shell's `packages`; `playbook-skills` runs first in its `shellHook`.
- The end-of-turn package is `turn-check = inputs.playbook.packages.${system}.playbook-turn-check;`. It lints every language the rules cover, lists untracked files, and in a flake with `nixosConfigurations` evaluates every host when `.nix` files or the lock changed, reporting a host that no longer evaluates or has new warnings, and in a flake with a `workarounds` check reports new workaround warnings the same way. A project with checks of its own keeps them as steps: `turn-check = inputs.playbook.lib.turnCheck { inherit pkgs; steps = [ <package> ]; };` runs the playbook's check, then each step, each exiting 1 with its report on stdout when the agent must act.
- Nothing in the project wires a harness: the system configuration enables `programs.playbook` from the playbook's `homeManagerModules.default` once, and every harness then runs `nix run .#turn-check` when a turn ends and `playbook-lsp` while it edits.
- With `programs.playbook.shell` enabled, every command an agent runs gets the playbook's baseline runtime (Bash, the core utilities, Git, jq, ripgrep, Python and Node.js), with the project's allowed `.envrc`, or else the flake's default dev shell, loaded on top and cached per state of the flake's `.nix` files and lock; inside a pipeline it skips `.envrc`. The dev shell carries only what this project needs beyond the baseline; do not write a runtime wrapper of the project's own.
- A Nix project with workaround probes merges `inputs.playbook.lib.workaroundProbes self.nixosConfigurations` into each system's `checks` (`//` inside `forEachSupportedSystem`). Any other flake declares workarounds in a root `workarounds.nix` and merges `inputs.playbook.lib.workaroundChecks { inherit pkgs; today = self.lastModifiedDate; workarounds = import ./workarounds.nix { inherit pkgs; }; }` the same way.
- When the project is the system configuration that enables `programs.playbook`, the harness already installs the locked skills, and `playbook-skills` leaves out each one it finds installed at the same version.
- The pipeline's lint command runs `nix flake check` and any project lint from a clean worktree, through `nix develop` with no approved `.envrc`.
- A template's `shellHook` runs `playbook-rules init <languages>` after `playbook-skills`. It seeds rules and tests once, stopping on later runs when `checks/sgconfig.yml` exists.
- In an existing project, use `nix run --inputs-from . playbook#playbook-rules -- add` to copy the rules it wants. Commit `checks/sgconfig.yml` even if it later deletes every rule.

## The editor

The doctor cannot see an editor.
Where the project carries editor settings, point the language server configuration at `playbook-lsp` for the languages the rules cover.
