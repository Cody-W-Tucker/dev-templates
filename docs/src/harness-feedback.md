# Wire your coding harnesses

Enabling the playbook once in Home Manager puts the project's rules in front of each coding harness while it works. The harnesses receive different parts of that feedback, depending on what each accepts.

```mermaid
flowchart LR
  you(["You"]) -->|"enable programs.playbook"| hm["Home Manager module"]
  hm -->|"writes hooks and plugins into"| harnesses["Claude Code, Codex, OpenCode,<br/>Pi and Antigravity"]
  hm -->|"adds language server when enabled"| grok["Grok"]
  harnesses -->|"Claude Code and Pi read"| lsp["playbook-lsp<br/>project rules"]
  grok -->|"reads project rules through"| lsp
  harnesses -->|"OpenCode and Antigravity append rule and nib warnings after edits"| editwarn["Post-edit warnings<br/>project rules and nib findings"]
  harnesses -->|"Claude Code and Pi append nib findings after edits"| editwarn
  harnesses -->|"Claude Code, Codex, Antigravity and OpenCode run"| ratchet["Ratchet<br/>pre-call guardrails"]
  harnesses -->|"each stops through"| turn["Turn check<br/>format and Nix evaluation"]
  harnesses -->|"Claude Code, OpenCode and Pi run commands in"| shell["Agent shell<br/>baseline runtime plus dev shell"]
  turn -->|"reports changed files and broken hosts"| project["Your project"]
  shell -->|"loads the project's dev shell"| project
  lsp -->|"reads rules from"| project
  editwarn -->|"reads rules and nib settings from"| project
  ratchet -->|"reads guidance from"| project
  hm -->|"exposes the skill bundle"| skills["Shared skills"]
  skills -->|"system configuration links into harnesses"| harnesses
  hm -->|"starts on Linux"| daemon["No Mistakes daemon<br/>see Check and ship a change"]
  daemon -->|"runs pipelines on"| project
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Home Manager module | One option configures each detected harness and exposes shared skills, the agent shell and the No Mistakes daemon. | [Home Manager module](../../nix/home-manager/) |
| Harness bridge | One bridge answers turn checks, appends post-edit warnings and serves project rules as language-server diagnostics. | [Harness package](../../harness/playbook-harness/) |
| Turn check and shell | The turn check formats changed files and evaluates Nix; the shell loads the project dev shell without `.envrc`. | [Turn check](../../tools/playbook-turn-check/) · [Turn check package](../../nix/turn-check.nix) · [Agent shell](../../harness/playbook-agent-shell/) |
| Rules and guardrails | Ratchet compiles project guidance into pre-call checks; the language server serves ast-grep rules; nib checks edited Nix files. | [Ratchet](../../vendor/ratchet/) · [Language server](../../tools/playbook-lsp/) · [Skills linking](../../tools/playbook-skills/) |

## What each harness receives

The module gives each harness the feedback it can take, so the five wired harnesses differ.

- **Editor diagnostics:** Claude Code, Pi and opted-in Grok; not Codex, OpenCode or Antigravity.
- **Post-edit warnings:** OpenCode and Antigravity append broken rules and nib findings to the edit result. Claude Code and Pi append nib findings only, because the language server already shows them the rules. Codex and Grok get neither.
- **Pre-call guardrails:** Claude Code, Codex and Antigravity check tool calls, OpenCode checks shell commands; Pi and Grok get none.
- **End-of-turn checks:** Claude Code, Codex, OpenCode, Pi and Antigravity; Grok's stop hook cannot answer its agent.
- **Agent shell:** Claude Code, OpenCode and Pi only.
- **What it relies on:** Home Manager options per harness; Grok needs one because Home Manager cannot detect it.
- **What you can change:** agent shell, Grok, extra instructions for Pi outside No Mistakes, nib rules and exemptions in `.nib.toml`.

## Turn check and agent shell

A turn check runs only in a flake project whose files or Nix state changed; the agent shell keeps commands repeatable.

- **What goes in:** changed files, changed `.nix` or lock, formatter, project turn-check package.
- **What comes out:** formatted changed files; when Nix changed, untracked `.nix` files and broken hosts; no package means nothing.
- **Who uses it:** the five wired harnesses; nothing runs inside a No Mistakes pipeline.
- **What it relies on:** `packages.turn-check` and formatter; failed dev shell falls back to baseline and retries after about a minute.
- **What you can change:** projects compose their own steps around this check.

## Shared skills and daemon

The module exposes the playbook and No Mistakes skills for the system configuration to install; it does not write them into a harness by itself. On Linux it runs the No Mistakes daemon as a user service, and a switch to a newer No Mistakes version restarts the daemon, interrupting any pipeline run in flight.
