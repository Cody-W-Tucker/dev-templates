---
name: playbook-report-issue
description: Use when the playbook itself got in the way during this work, such as a check firing on correct code, a message that sent you the wrong way, the doctor or a skill being wrong, or wiring that broke. Offer the person to file it as an issue on the playbook's repository; send nothing until they agree.
disable-model-invocation: false
---

# Report an issue

This is for what the playbook got wrong; something new worth sharing goes through `playbook-request-feature`.

## When to offer

Offer when the playbook, not the project, caused the friction:

- A check fired on code that was right, or missed code that was wrong.
- A check's message led you to a workaround instead of the fix.
- `playbook-doctor`, `playbook-lint`, the turn check or a playbook skill failed, or said something untrue about this project.
- Wiring the playbook in needed a step no guide covered.

Do not offer for the project's own bugs, or for a check doing its job on code that needed changing.

At the end of your turn, say in one or two sentences what you noticed, and ask whether to file it.
Do nothing more unless the person agrees.

## Draft it

Fill every section of [the bug report template](issue-template.md), which is the repository's GitHub issue template.
The title says what the playbook did wrong, in one line.

Follow [the submission procedure](submission.md) to find the version and, only with approval of the exact draft, submit it.
