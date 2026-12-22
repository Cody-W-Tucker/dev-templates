# `astro-init` keeps existing files and ignores installed skills

In a non-empty directory, `astro-init` now keeps the template's `AGENTS.md` text and appends Astro's, keeps your `.gitignore` entries and adds Astro's missing entries, and names the package after the project directory. When any other generated file already exists, it lists the conflicts and changes nothing. New projects ignore `.agents/` and `.claude/` in ESLint and Prettier, so installed skills do not fail the lint.

## Apply it

An existing Astro project cannot re-run `astro-init`: it exits when `astro.config.mjs` or `astro.config.ts` exists. Add the ignores yourself:

1. Add `'.agents/'` and `'.claude/'` to the `ignores` list in `eslint.config.mjs`.
2. Add `.agents/` and `.claude/` lines to `.prettierignore`.

Run `npm run lint` and `npm run format:check` to confirm they pass.
