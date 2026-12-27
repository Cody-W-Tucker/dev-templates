# Audit existing code

Change nothing until the person chooses what to fix.

1. Run the project's own lint and tests the way its docs say, and skip what they report. Say which ones could not run.
2. Ask the skill's questions, starting where a silent failure costs most.
3. Reproduce each suspect in a throwaway copy, never against live data. Run `git init` and commit in the copy if its tests need a repository. Mark a suspect you did not reproduce as read only.
4. Look for the reason the code is that way in its commits, decisions, docstrings and tests. Report a stated choice as deliberate, not as a fault. A fixture that merely relies on a gap is not a decision; ask the person.
5. Report a short ranked list. For each finding give the rule, where it breaks, what the user would meet, the evidence and the smallest fix.
6. Label each finding:
   - **any project**: a shared check could catch it. Give the exact pattern, how often it occurs here and how many of those are real.
   - **one fact**: a check in this project could catch it once the fact is stated. State the fact.
   - **judgment**: neither.

A fix is finished when the rule is locked in, not when the one case is patched.
After the report, offer an **any project** pattern to the playbook with `playbook-request-feature`.
