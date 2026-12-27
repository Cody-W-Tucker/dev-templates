# Verify real user workflows

Instead of accumulating mock-heavy unit-test suites, Playbook proves changes by pairing fast deterministic flake checks with live scenario runs driven the way a user experiences the product.

## How a change is proven

Deterministic checks in `nix flake check` and end-of-turn evaluation carry everything a compiler or linter can prove. For behavior a person meets directly, verification runs only when changed paths touch that experience:

In a Nix project, the deterministic pass also lints Nix files for evaluation patterns that make builds slow. A warning fails lint, and its automatic fix applies when you ask lint to fix findings. Silence one finding with a rule-specific `# nixperf: ignore[...]` comment; that exact directive is the one Nix comment the no-comments rule accepts.

Workflow steps get a similar guard. Lint fails a piped `run:` step without a configured shell or a top-level `pipefail` setting. It names the file, job and step and points to `shell: bash`; a failed left side otherwise reads as success. Unreadable workflow YAML and unparseable scripts fail the same way.

| Project surface | How it is verified |
| --- | --- |
| System or server configuration | Boot a throwaway virtual machine from the real declaration and use the service as a client would. |
| Website | Build, serve and exercise every changed page in a real browser across real screen sizes, keyboard navigation and reduced motion. |
| Client automation | Run against a sample of real inputs and compare the output with what the client expects. |
| Library | Exercise it through a small caller program matching real usage. |
| Stateful or concurrent root | Drive many seeded and overlapping action sequences with a model run (see [optional integrations](integrations.md)). |

When a project declares user-facing needs, verification starts from those needs and drives the affected experience directly. The run itself is the evidence: your agent reports what it drove, what it observed and what it could not verify locally.

## Why automated tests are discouraged

In Python and JavaScript-family projects, lint hints against writing new automated test suites. When a scenario check proves a user path end to end, redundant unit tests covering fragments of that same path are deleted in the same change.

One exception is a workaround probe: a small check that reproduces an upstream bug so its check fails with removal steps once upstream fixes it.

## Hard human boundaries

The agent that writes a change never verifies it: the No Mistakes pipeline does. Public copy, spending money and sending external messages always wait for a person, regardless of what automated checks say.

## How it's built

- [Verify skill](../../skills/playbook-verify/)
- [Nix evaluation lint](https://github.com/ryantm/nixperf)
- [No-automated-tests lint rules](../../checks/rules/)
- [Stateful model integration](../../integrations/tear/integration.json)
- [Playbook lint](../../tools/playbook-lint/)
- [Shared agent instructions](../../starter/agents/AGENTS.md)
