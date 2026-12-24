# Wire your coding harnesses

Enabling the playbook once in Home Manager gives every supported coding harness the same live diagnostics, command guardrails, end-of-turn checks and shared skills.

## Feedback while your agent works

Instead of waiting for a pull request to fail, checks surface directly in the session:

- **Editor diagnostics:** Claude Code, OpenCode, Pi and optionally Grok receive live ast-grep diagnostics from your locked playbook rules and local `checks/rules/` as code is edited.
- **Pre-call guardrails:** Ratchet checks each tool call in Claude Code, Codex and Antigravity CLI — and each shell command in OpenCode — against rules compiled from your project's Markdown guidance. It blocks forbidden actions before they run or holds them for your approval.
- **End-of-turn checks:** When `.nix` files or `flake.lock` changed since the previous turn, the check runs automatically. It formats changed `.nix` files with your flake's formatter and lists them, reports untracked files and hosts that stopped evaluating, stays silent when nothing changed, and skips runs inside a No Mistakes pipeline. If formatting fails, your agent must fix it; without a formatter, files stay untouched.

## Consistent agent shell

Turning on the playbook agent shell in Claude Code, OpenCode and Pi runs every agent command inside a consistent baseline runtime layered with the project flake's default dev shell. It never loads or approves `.envrc`, so projects keep their dev shells lean and reproducible.

## Shared skills and daemon

The Home Manager module also exposes the shared skill bundle — the playbook skills and No Mistakes.

On Linux, Home Manager manages the No Mistakes background daemon. Switching to a newer No Mistakes version restarts the daemon automatically, which interrupts any pipeline run currently in flight.

## How it's built

- [Home Manager module](../../nix/home-manager/default.nix)
- [Harness hook and LSP bridge](../../tools/playbook-harness/)
- [End-of-turn evaluator](../../tools/playbook-turn-check/)
- [Agent shell runtime](../../tools/playbook-agent-shell/)
- [Ratchet guardrail package](../../vendor/ratchet/default.nix)
