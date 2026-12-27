# vendor

Read the root `AGENTS.md` first.

- Each vendored tool is a `callPackage` recipe at `vendor/<name>/default.nix`, exposed as `packages.<name>`.
- Pin upstream versions in the recipe and update hashes with the version. Keep any `package-lock.json` beside an npm package recipe in sync with it.
- Vendored tools must work unchanged in any project. Keep project or framework adapters out of `vendor/`.
- Verify a package recipe by building `.#<name>`. The pipeline runs lint and builds.
