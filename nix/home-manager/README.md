# nix/home-manager

This directory holds the Home Manager module `programs.playbook`. Enable it once to wire every supported coding agent harness to the locked playbook.

```nix
programs.playbook.enable = true;
```

The module adds configuration for each harness that Home Manager has an option for and that is enabled. The packages only it installs, `playbook-harness` and `playbook-agent-shell`, live in `harness/`.

## Options

| Option | Effect |
| --- | --- |
| `programs.playbook.enable` | Installs the harness package, shared skills, and per-harness hooks and language server. |
| `programs.playbook.shell` | Runs agent commands in the playbook agent shell instead of the harness default shell. |
| `programs.playbook.interactiveContext` | Instructions Pi receives only when No Mistakes did not start it, such as a standing permission to merge. |
| `programs.playbook.grok` | Adds the playbook language server to Grok, which Home Manager cannot detect. |
| `programs.playbook.skills` | Read-only bundle of shared skills that the harness configuration installs. |

## What the module wires

| Harness | Playbook integration |
| --- | --- |
| Claude Code | Language server plugin, ratchet `PreToolUse` hook, post-edit nib findings in context, end-of-turn `Stop` hook, and optional agent shell. |
| Codex | Ratchet `PreToolUse` hook and end-of-turn `Stop` hook. |
| OpenCode | Post-edit rule and nib warnings in the edit result, ratchet shell command hook, end-of-turn check after a successful run, and optional agent shell. |
| Pi | Language server config, post-edit nib findings in the edit result, end-of-turn check extension, optional `interactiveContext` for sessions No Mistakes did not start, and optional agent shell. |
| Antigravity CLI | Ratchet `PreToolUse` hook, post-edit rule and nib warnings in the edit result, and end-of-turn `Stop` hook. |
| Grok | Language server config when `programs.playbook.grok` is enabled. |

The module also installs the shared skill bundle from the playbook plus the No Mistakes skill. On Linux, it runs the No Mistakes daemon as a systemd user service under `~/.no-mistakes`. A Home Manager switch to a newer No Mistakes version restarts the daemon and interrupts a pipeline run in flight.

The agent shell uses the playbook baseline runtime with the project's default dev shell loaded on top. It never loads or approves `.envrc`.

Read [Wire your coding harnesses](../../docs/src/harness-feedback.md) and [Check and ship a change](../../docs/src/ship-changes.md) for the experience.
