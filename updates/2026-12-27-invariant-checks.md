# Checks for hidden failures and unhandled states

`playbook-lint` now fails on a GitHub workflow step that pipes commands without `pipefail`, because a failed command before the pipe reads as success. A new Python hint reports a handler that turns a failed read into an empty value. Both arrive with the lock, along with the `playbook-invariants` skill.

The Node, Bun, Astro and Go templates also gained lint settings for unhandled switch cases and, except in Go, for async work nobody waits for. Templates are copied once, so an existing project adds those itself.

## Apply it

1. Run `playbook-lint`. For each workflow it names, add this at the top level and run it again:

   ```yaml
   defaults:
     run:
       shell: bash
   ```

   A step that starts failing afterwards was hiding a failure. Fix its command instead of removing the setting. A `grep` that may match nothing needs its exit status 1 handled.

2. In a project with `biome.json`, add this under `linter.rules`. It was tested with Biome 2.6.8; if Biome rejects either name, update the project's `nixpkgs` first.

   ```json
   "nursery": {
     "noFloatingPromises": "info",
     "useExhaustiveSwitchCases": "error"
   }
   ```

   If `scripts/lint.sh` came from the template, also append the block that prints hints, because the script otherwise shows Biome's report only when it fails:

   ```bash
   if [[ "$report" =~ (^|$'\n')Found\ [0-9]+\ info ]]; then
     echo "biome lint hints (not failing the lint):"
     printf '%s\n' "$report"
   fi
   ```

3. In an Astro project whose `eslint.config.mjs` came from the template, add `languageOptions: { parserOptions: { project: true, tsconfigRootDir: import.meta.dirname } }` beside the `rules` that set `@typescript-eslint/no-explicit-any`. Add these to those rules:

   ```js
   '@typescript-eslint/no-floating-promises': 'warn',
   '@typescript-eslint/switch-exhaustiveness-check': 'error',
   ```

   Then add `'**/.*.{js,cjs,mjs,ts}'` to the final `ignores` list, because type-aware lint cannot read dotfile configs.

4. In a Go project, add `exhaustive` to `linters.enable` in `.golangci.yml`, and `exhaustive: { default-signifies-exhaustive: true }` to `linters.settings`.

5. Fix what the new settings report. For a deliberate fall-through, write the remaining cases out.
