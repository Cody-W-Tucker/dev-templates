# No comments

A comment explains or defers a problem instead of resolving it, goes stale where nobody looks, and an agent reads it as a rule.
This step accounts for every comment in the project: what carries weight is moved onto something that holds it, what exposes a weakness gets addressed, and the rest is deleted.

## Take the inventory

```sh
ledger=$(git rev-parse --git-path playbook-comments.json)
nix run --inputs-from . playbook#playbook-comments -- inventory > "$ledger"
```

The ledger lists every comment the checks see, each with an id, a place and an empty outcome.
It lives in Git's own directory, so it is never committed.

## Account for each one

Read each comment for what it carries, then set its `outcome`, and its `where` when it went somewhere:

- **`deleted`:** it says nothing the code needs, or it props up a lax standard: restating the code, commented-out code, "for now", a sign-off on a shortcut.
- **`code`:** the code can say it; rename, restructure or type the code, then delete the comment.
- **`mechanism`:** it describes something worth enforcing; make it a check, a test or a type, and put its path in `where`. Two kinds come up most:
  - An upstream workaround, a patch, flag or pin that exists because something upstream is broken: declare it as a dated workaround (`playbook.workarounds.<name>` in a Nix project, see `playbook-workarounds`), so it asks to be reviewed and removed instead of staying forever.
  - Behaviour another component relies on, such as a field a caller reads, a value a consumer must never receive or an order a later step depends on: write an example test at the component's boundary, input in and expected output out, so it pins what the code does and leaves how free to change.
- **`decision`:** it holds a lesson or a reason the project must keep that the code cannot show; add it to the project's summary of what its comments taught, where it records decisions, and put that place in `where`.
- **`fixed`:** it exposes a weakness, such as a workaround or a known bug, that can be fixed now; fix the cause.
- **`recorded`:** it exposes a weakness too large to fix in this change; record it as an open problem where the project tracks work, and put that place in `where`.

Prefer `mechanism` to `decision` whenever ignoring the comment would break something someone can observe; a note protects the code only from an agent that thinks to look it up.

This step never changes agent instruction files; what a comment says never moves into them.
A comment a tool needs to work, such as a shebang, a type-checker directive or a formatter switch, is not in the ledger; the checks already allow those.
Never switch a check off to keep a comment.

## Prove it

```sh
nix run --inputs-from . playbook#playbook-comments -- verify "$ledger"
nix run --inputs-from . playbook#playbook-comments -- show "$ledger"
```

`verify` passes only when every comment has an outcome and every moved one says where it went.
Put the `show` table in the change's description, so a person can review every comment's fate in one place, and confirm `playbook-lint` reports nothing.
