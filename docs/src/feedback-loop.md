# Feed lessons back upstream

Playbook improves across every adopting project by turning real friction into deterministic checks and delivering them through one flake lock update. You can also file directly on GitHub, where bug report and feature request forms ask for the same sections your agent would fill.

## Reporting a playbook bug

When the playbook itself gets in the way — a shared rule fires on valid code, a message misleads your agent, or wiring breaks — your agent offers to file an issue against the playbook repository. Nothing is sent until you review and agree.

## Proposing a shared improvement

When work in a downstream project proves a recurring lesson, a check or a skill other projects would benefit from, your agent offers to share it upstream as a feature request. Because downstream projects never fork playbook rules locally, this is also how a shared rule evolves for everyone. Again, nothing is sent without your go-ahead.

## Lesson provenance and guidance checks

Every shared rule in the playbook links back to a recorded lesson capturing the real failure that justified it, so rules do not accumulate without evidence.

Before merge, guidance linting (`ratchet`) checks agent instructions and skills for conflicts, stale references and unchecked claims — failing lint when instructions contradict themselves or point at missing pieces.

## How it's built

- [Report-issue skill](../../skills/playbook-report-issue/)
- [Request-feature skill](../../skills/playbook-request-feature/)
- [GitHub issue templates](../../.github/ISSUE_TEMPLATE/)
- [Rule lessons and checker](../../checks/lessons/)
- [Lessons CLI](../../tools/playbook-lessons/)
- [Guidance linter](../../vendor/ratchet/)
