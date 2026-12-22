# Adopt the playbook checks

Adoption adds the locked starter rules to an existing project. Your own rules stay in `checks/rules`.

## What changes in your project

A `checks/playbook.yml` file appears in your project after the first dev shell. It names the adopted languages. You commit it.

Your dev shell carries the playbook tools together, Prettier included. The doctor reports a shell without them.

For a GitHub repository, the doctor also checks live branch protection. A daily audit then reports later drift. [Protect a repository on GitHub](../../updates/2026-12-19-repository-protection.md) gives the adoption steps.

No copy of a playbook rule lives in your repository. The rules run from the version you lock. Your editor shows them while you edit. `nix flake check` runs them with your rules.

You cannot keep your own version of a playbook rule. The lint refuses a local rule with a playbook rule's id. Delete the copy with its tests, and send the change it makes home as a feature request. A rule only this project needs keeps its own id and stays.

Claude Code, Codex and Antigravity run ratchet before each tool call, and OpenCode before each shell command. Ratchet checks the call against rules compiled from the project's markdown guidance. A rule can block the call before it runs, or hold it until the person approves.

The lint also typechecks agent guidance, such as skills and instruction files. It reports conflicts, unchecked claims and stale references. An error fails the lint that gates the change.

In a Python, JavaScript, TypeScript or TSX project, the lint hints on automated test code. Your agent proves the change by exercising the affected workflow and reporting what it observed instead.

Adoption wires the project once. After that, moving the lock is the whole update for rules, agent instructions and tools. New and changed pieces arrive with it. Your `AGENTS.md` points at the shared instructions instead of carrying a copy of them.

The doctor notes an `AGENTS.md` over 8,192 bytes. The note is advisory. Move detail into linked files and keep the root file lean.

The doctor also notes paragraphs in your `AGENTS.md` that match the locked shared instructions. It names their line numbers. A heading alone brings no note. Delete the copied paragraphs. Keep your project's own overrides.

A project may run without the playbook input. Every playbook command then runs the newest published version. Nothing pins its rules or tools. Add the input when a run must be repeatable.

Every template in [`src/`](../../src/) already wires this baseline. In a project started from a template, the first dev shell writes `checks/playbook.yml` for you. In an existing project, adoption adds the same file through the bootstrap. Each rule origin lives in [`checks/lessons/`](../../checks/lessons/).

## Which findings need a decision

The turn check reports untracked `.nix` files and hosts that no longer evaluate. You see its report at the end of the agent turn.

A workaround warning names its removal steps and the affected files. It stays visible while the entry is obsolete or past review. You decide when removal is safe.

A new root without a need reaches you as a review question. You decide whether the root serves an experience worth recording.

Missing or weakened GitHub protection reaches you as a doctor finding. When GitHub is unreachable or unreadable, the doctor reports protection as unverified instead. Unverified is not adopted, so you repeat the check with GitHub access.

## Which offers you can decline

Some findings are decisions, not faults. You switch a rule off with its reason in `checks/playbook.yml`. Review checks that each switched-off reason still holds for this project. You answer a review question about a root with the experience it serves, or accept leaving it unexplained.

Separately, the doctor offers optional integrations: outside tools that apply to your project and are not on the dev shell yet. Bootstrap's Integrate step asks whether you take each one. You take only the ones you want; the doctor keeps offering the rest.

## Changing it

| To change | File |
| --- | --- |
| Starter rules | [checks/rules](../../checks/rules/) |
| Playbook tools | [tools/playbook-tools/default.nix](../../tools/playbook-tools/default.nix) |
| Shared agent instructions | [starter/agents](../../starter/agents/) |
| Rule origins | [checks/lessons/](../../checks/lessons/) |
| Repository protection audit | [.github/workflows/protection.yml](../../.github/workflows/protection.yml) |
| Doctor protection check | [tools/playbook-doctor/doctor.sh](../../tools/playbook-doctor/doctor.sh) |
| Workaround options | [nix/workarounds.nix](../../nix/workarounds.nix) |
| Need options | [nix/needs.nix](../../nix/needs.nix) |
| Ratchet package | [vendor/ratchet/default.nix](../../vendor/ratchet/default.nix) |
| PreToolUse hooks | [nix/home-manager/default.nix](../../nix/home-manager/default.nix) |
| OpenCode permission hook | [nix/home-manager/opencode.js](../../nix/home-manager/opencode.js) |
