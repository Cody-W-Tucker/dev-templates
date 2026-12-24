# Add optional integrations

Playbook's core stays small so every project carries only what applies broadly. Outside tools that fit specific kinds of projects ship as optional integrations offered only where they apply.

## Available integrations

| Integration | Applies to | What you get |
| --- | --- | --- |
| **Langfuse** | Projects running coding agents | Query your Langfuse deployment for turn costs, tool failures and recurring corrections directly from your dev shell. |
| **Ghost** | Astro and Next.js websites | Keep brand voice and visual judgment in `.ghost/` pulled only when a task needs it, instead of bloating `AGENTS.md`. |
| **Tear** | Stateful services, queues and CLIs | Drive a stateful root through seeded and overlapping action orders, shrinking concurrency or state bugs into a replayable token. |

## How offers work

During bootstrap or a doctor check, Playbook inspects your project and offers only integrations that fit and are not wired into your dev shell yet. You accept only what you want.

Declining an integration is not a failure and never blocks a pull request. The doctor keeps offering declined integrations on future checks in case your project grows into them later.

## How it's built

- [Integration registry](../../integrations/)
- [Integration matcher](../../tools/playbook-integrations/)
- [Langfuse integration](../../integrations/langfuse/)
- [Ghost integration](../../integrations/ghost/)
- [Tear integration](../../integrations/tear/)
