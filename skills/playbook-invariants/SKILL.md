---
name: playbook-invariants
description: Use when you add or change something with a status, a lifecycle, saved progress, a lock or a rule about who may do what and when, or when the person asks to audit code for weak invariants or implicit state machines.
disable-model-invocation: false
---

# Invariants and states

Name what must always be true and which states exist, then make the code refuse anything else.
Lint reports the mistakes visible in any code. This skill is for the rules only this project knows.

For an audit of existing code, read [audit](./references/audit.md) and use the questions below.

## Before the first write

1. **States.** List them, including the ones that get forgotten: failed, unknown, unreadable, interrupted, partly done. Give them one named type, because lint cannot check a loose string.
2. **Moves.** For each move, say what must be true first and which code owns it. Refuse every other move.
3. **Rules.** Write each as one sentence that is true or false, such as "a record only replaces one from the same owner".
   - Cover what must eventually happen as well as what must never happen, such as "a rerun after an interruption finishes or says why it cannot". Code that does nothing keeps every "never" rule.
   - Write what the rule assumes beside it, such as one writer at a time or a service that reports its own state truthfully.
   - Name one input or order of events that would break it. If you cannot, the rule is too vague to protect.
4. **Protection.** Use the first that fits:
   1. a type or structure that cannot hold the bad state
   2. a refusal where the data enters, under the same lock as the write
   3. a constraint in the database or in Nix
   4. an assertion where the rule is relied on
   5. a rule in the project's own `checks/rules/`, when one stated fact makes it mechanical, such as "only this file changes the status"

Use an explicit state machine only when several callers move the same thing through several states. A named type and one guard usually do.

## Questions that find real faults

- **Who skips the rule?** Find where the code already enforces it, then check every sibling path. A rule kept in one place and missing in the next is the most common fault.
- **Can the guard still fire?** Trace what feeds it today. A renamed key, a removed caller, a missing field or a value of the wrong type can leave a guard that always passes.
- **What happens between the check and the write?** Load, change and save need one lock. Checking that a file is absent and then writing it needs an exclusive create.
- **Does unreadable look like empty?** Make the read fail. The caller must report a failure in the way the tool promises.
- **Does the validator cover the reader?** Every field read later without a fallback must be checked when the record is accepted, including fields that are present but null.
- **Can a move go backwards?** Try to replace a finished thing with an unfinished one, or to reuse old evidence for a new run.
- **Are two names for one thing equal?** Normalize case, spaces and paths in one place before comparing them.
- **What does it claim that it did not see?** Trace each "done", "merged", "passed" and "validated", in output and in docs, to the evidence for it.

## Drive it

For anything that saves state, use a throwaway copy with its own state directories:

1. Run two changing commands at once, many times, and count what survived.
2. Make an input unreadable, then malformed.
3. Kill it midway and rerun.
4. Change its input while it runs.
5. Make each outside call fail before it takes effect, then after, then with a cut-off reply. Rerun, and compare what the code says happened with what did.
