# Astro sites are readable by agents

`astro-init` now sets up every new Astro site for AI agents: a Markdown copy of each page, `llms.txt` and `llms-full.txt` from `astro-agent-markdown`, a sitemap from `@astrojs/sitemap`, a `robots.txt` that allows search and AI input but not training through `Content-Signal`, and a `JsonLd` component. The new `playbook-agent-ready` tool checks a built site for all of it, and the Astro template's No Mistakes lint step runs it through `npm run check:agents`.

## Apply it

In an existing Astro project made from the template:

1. Run `npm exec -- astro add sitemap astro-agent-markdown --yes`. Set `site` to the real URL in the Astro config and change the integration to `agentMarkdown({ llmsTxt: { full: true }, contentSignal: { search: true, aiInput: true, aiTrain: false } })`.
2. Remove any `public/robots.txt` and add `src/pages/robots.txt.ts` and `src/components/JsonLd.astro` as `src/astro/scripts/astro-init.sh` writes them. Use `JsonLd` in the base layout, and give every page a `<meta name="description">`.
3. Add `"check:agents": "astro build && playbook-agent-ready dist"` to `package.json` scripts.
4. Add `inputs.playbook.packages.${system}.playbook-agent-ready` to the `check` dev shell's packages in `flake.nix`, and append `&& sh scripts/with-check-tools.sh npm run check:agents` to `commands.lint` in `.no-mistakes.yaml`.

Run `npm run check:agents` and fix what it reports.
