<!-- BEGIN:nextjs-agent-rules -->

# Next.js: ALWAYS read docs before coding

Before any Next.js work, find and read the relevant doc in `node_modules/next/dist/docs/`. Your training data is outdated; the docs are the source of truth.

<!-- END:nextjs-agent-rules -->

Temporary workarounds are declared in `workarounds.nix` with a reason, upstream, reviewBy, breaks, undo and files; `nix flake check` and the turn check warn with the removal steps once one is obsolete, past its review date or its probe stops reproducing.

## Map and needs

The code is the map: `npx knip` lists files, exports and dependencies nothing uses; add it to `devDependencies` so `playbook-roots` runs it.
A root is what nothing in the project uses because its user is outside it, such as a command a person runs or an entry point another program calls.
`playbook-roots` lists what nothing calls, minus the `servedBy` names in `needs.nix`: each is dead, so delete it, or a root whose need is undeclared.
Declare a need in `needs.nix` only where someone outside the project relies on a root and the reason is not obvious: `<name> = { experience = "What its user sees, hears or does."; servedBy = [ "<the name playbook-roots shows>" ]; };`.
Verify drives a need's experience when a change touches what serves it, and a workaround that protects one names it in `keeps`.
