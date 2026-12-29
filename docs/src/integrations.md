# Add optional integrations

Optional outside tools ship as small packages with a record that says what they give the loop and when to offer them. A project adds only the packages the person accepts, and a tool's skills arrive with its package.

```mermaid
flowchart TB
  you(["You"]) -->|"run playbook-doctor"| doctor["playbook-doctor"]
  record["integration.json<br/>applies, package, setup, status"] -->|"tested against project file"| doctor
  doctor -->|"finds package missing and applies"| offer["Offer line"]
  offer -->|"offers it for your acceptance"| you
  you -->|"accept an integration"| boot["Bootstrap Integrate step"]
  boot -->|"adds the package to"| shell["Default dev shell"]
  boot -->|"hands setup to a new session"| you
  shell -->|"puts program on PATH, skills under share/skills"| skills["playbook-skills"]
  skills -->|"links integration skills into"| project["Project skills folders"]
  shell -->|"record names a check, so lint runs"| lint["playbook-integrations run"]
  lint -->|"runs program check only when ready path exists"| program["Packaged program check"]
  doctor -->|"reports on dev shell"| shell
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Integration records | Each record states its status, what it serves and holds, the applicability test, package, setup, and when to settle or retire it. | [Integration registry](../../integrations/) |
| Doctor offers | Doctor tests each non-retired record against the project and offers it when its package is missing from the dev shell; offers never fail. | [Doctor](../../tools/playbook-doctor/) · [Integration tool](../../tools/playbook-integrations/) |
| Skill linking | An integration's skills are linked while its package is on the dev shell and unlinked when the package leaves; one record may list several skills sharing its program. | [Skills linking](../../tools/playbook-skills/) |
| Integration checks | `playbook-integrations run` runs a record's check only when its ready path exists. Bootstrap adds it to lint; the doctor does not check that it did. | [Integration tool](../../tools/playbook-integrations/) |
| Ghost | Trial brand and voice guidance in `.ghost/` for Astro and Next.js sites, loaded only when a task needs it. | [Ghost](../../integrations/ghost/) |
| Langfuse | Settled CLI and skill to query harness traces in a Langfuse deployment for turn costs, tool failures and repeated corrections. | [Langfuse](../../integrations/langfuse/) |
| StarSling | Trial audit skills — ci-speedup, ci-score and ci-secure — that find slow, wasteful or exploitable GitHub Actions from run history and workflow files. One record lists all three under the single ci-speedup program. | [StarSling](../../integrations/starsling/) |
| Tear | Trial model runs that drive stateful roots through overlapping action orders and shrink failures to replay tokens. | [Tear](../../integrations/tear/) |

## From offer to wired package

An offer asks for a decision; wiring is one package on the dev shell, and setup stays with the person.

- **What goes in:** non-retired records and each applicability test's project file, such as `package.json` or `flake.lock`.
- **What comes out:** offers for missing applicable packages; accepted packages on dev shell, skills linked, checks in lint when named.
- **Who uses it:** you decide; bootstrap wires and hands off setup; `playbook-integrations run` checks in lint.
- **What it relies on:** program on `PATH` and skills under `share/skills`; `ready` path before check.
- **What you can change:** decline an offer, which returns later; move a record between trial, settled and retired.
