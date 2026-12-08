# Code smell rules

The starter rules now cover more than comments. They catch swallowed errors, dead and unreachable code, type escape hatches, hardcoded secrets, unsafe HTML, oversized files and functions, deep nesting, shared mutable state and other smells, across Python, TypeScript, TSX, JavaScript, Go, Bash and Elixir. Python, Go and Elixir also get their first rules, including `no-comments`. Next.js projects get rules for the client and server boundary and the router conventions.

They come from the checks a cleanup scan kept finding in agent-written code. Every one is an error from the start, and `lessons/` records where each came from. Where one causes friction that isn't worth it, switch it off with a reason, and send that reason home so the playbook can relax it.

## Apply it

1. Bring in the rules for the project's languages:

   ```sh
   nix run --inputs-from . playbook#playbook-rules -- add
   ```

   A Next.js project also names the framework, once; after that `status`, `add` and `update` include its rules:

   ```sh
   nix run --inputs-from . playbook#playbook-rules -- add nextjs
   ```

   If the project's dev shell hook still runs `playbook-rules init` with a fixed language list, add `python`, `go`, `elixir` or `nextjs` to it where they apply, so a fresh clone gets the same rules.

2. Run `playbook-lint`. Expect findings; each message says what to write instead. Fix them in the code. Only switch a rule off, with `severity: off` and a `metadata.disabled` reason, when it does not fit this project's kind of work.
3. Commit the new rules, their tests and the fixes, then run `nix flake check` and `playbook-doctor`.
