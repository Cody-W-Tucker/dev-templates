# Verify real user workflows

Verification pairs fast deterministic checks with driving the changed experience the way a person meets it. A passing unit test proves nothing about the user's path; the run of the scenario is the evidence.

```mermaid
flowchart LR
  change["Changed paths"] -->|"compiled, linted and evaluated by"| static["Deterministic checks<br/>turn check, flake checks, lint"]
  change -->|"touches a declared experience"| needs["Recorded needs<br/>experience and roots"]
  needs -->|"names what to drive"| verify["Verify skill<br/>choose scenario"]
  verify -->|"drives the real VM, browser, client or model"| surface["User path<br/>server, site, automation, library"]
  surface -->|"output recorded in the change"| evidence["Evidence<br/>what ran, observed and missed"]
  pipeline["Pipeline test step"] -->|"runs changed-path scenarios"| verify
  verify -->|"replaces redundant tests with"| clean["Delete old unit tests"]
  change -->|"new test code is flagged by"| hints["No-automated-tests hints"]
  tear["Tear model runs<br/>optional integration"] -->|"drives concurrent stateful roots"| surface
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Deterministic checks | End-of-turn evaluation, flake checks, nib, lint rules, Nix evaluation lint and workflow pipe checks carry what a tool can prove. | [Lint runner](../../tools/playbook-lint/) · [Turn check](../../tools/playbook-turn-check/) · [Root flake](../../flake.nix) |
| Verify skill | Operator-invoked guide chooses the scenario for the user path and wires it into flake checks or the pipeline test step. | [Verify skill](../../skills/playbook-verify/) |
| Needs and roots | Declared experiences name the roots and locations a change affects, so verification starts from the person's path. | [Needs module](../../nix/needs.nix) · [Roots tool](../../tools/playbook-roots/) |
| No-automated-tests rules | Hint rules discourage new test suites in Python, JavaScript, TypeScript and TSX; a workaround probe is the exception. Go, Elixir and shell have no such rule. | [Shared rules](../../checks/rules/) |
| Stateful model runs | The Tear integration offers seeded, overlapping action models with replay tokens for stateful roots. Outside calls fail on purpose, and a pass counts which actions ran and succeeded. | [Tear integration](../../integrations/tear/) |

## What proves a change

Deterministic checks handle what a tool can prove; a user-facing change is driven where the person meets it.

- **What goes in:** changed paths, declared needs and workarounds, and pipeline test instructions.
- **What comes out:** one scenario per affected path (VM, browser, sample run, caller program or Tear model), with evidence in the change.
- **Who uses it:** agent chooses and wires it, pipeline runs it, writing agent never verifies its change.
- **What it relies on:** `nix flake check`, declared experience, Tear package for stateful roots, and a stand-in that follows the service's documentation; model evidence names what ran only against a stand-in.
- **What you can change:** scenario and layer; fast checks in flake, slow in pipeline test, redundant tests deleted with it.

## Deterministic checks

Cheap checks catch faults that a later scenario would hide.

- **What comes out:** Nix evaluation lint fails on slow patterns, with one rule-specific ignore comment accepted; workflow lint fails a piped step without a configured shell or `pipefail`. This repository's lint check runs nib under its `.nib.toml` instead of statix and deadnix. Starter templates keep statix and deadnix.
- **Who uses it:** every project naming a language with shared rules; projects with other languages keep their own linter and the Nix checks.
- **What it relies on:** `playbook-lint` in the dev shell and in pipeline lint.
- **What you can change:** fix code, tune project rules or record a workaround instead of hiding a failure.
