# Markdown formatting comes from the playbook lock

Every template's dev shell now carries Prettier from its `playbook` input, at the version the locked Nixpkgs ships.
A project therefore formats Markdown with the tool its lock already pins, instead of carrying its own copy.
Formatting stays opt-in: no hook and no pipeline step runs it.
Configuration and ignore files stay with the project, and Prettier respects both, so a project's `.prettierignore` keeps its meaning.

## Apply it

1. Update the playbook input.
2. Add `inputs.playbook.packages.${system}.prettier` to the default dev shell's `packages`, beside `playbook-lint`.
   A dev shell that already carries its own `pkgs.prettier` drops that line instead.
3. Format Markdown explicitly from the project root:

   ```sh
   nix develop -c prettier --check '**/*.md'
   nix develop -c prettier --write '**/*.md'
   ```
