# Track workarounds and roots

Temporary upstream fixes and forgotten external entry points quietly accumulate debt. Playbook turns both into declared, self-auditing records that warn on builds or raise questions in review.

```mermaid
flowchart TB
  you(["You"]) -->|"pin, patch or force beside the code"| fix["Workaround in NixOS,<br/>Home Manager or flake"]
  fix -->|"declares"| entry["Workaround entry<br/>reason, review date, undo, probe"]
  entry -->|"names the need it protects"| need["Need entry<br/>experience and servedBy or at"]
  entry -->|"evaluated on every build"| build["Every build and flake check"]
  build -->|"past date, obsolete or probe fails"| warning["Build warning or failing probe check"]
  warning -->|"prints files and removal steps"| you
  you -->|"declares why an entry point exists"| need
  kintsugi["Kintsugi<br/>needs schema"] -->|"defines entries, aliased as playbook.needs"| need
  need -->|"covers roots at declared locations"| roots["playbook-roots<br/>NixOS hosts and code"]
  roots -->|"lists unexplained and lost roots"| you
  roots -->|"reports added roots and lost needs"| review["Pipeline review"]
  review -->|"raises each root for your answer"| you
  g1["GAP: added roots are compared only for NixOS hosts, not code"]:::gap
  roots -.- g1 -.- review
  classDef gap stroke:#d33,stroke-width:3px,color:#d33
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Workarounds | A dated entry warns on every build once its review date passes, its predicate turns true or its probe stops reproducing the breakage. | [Workarounds module](../../nix/workarounds.nix) |
| Needs | Each entry states an experience someone outside the project relies on and the roots or locations that serve it. Kintsugi owns the schema; `playbook.needs` is an alias, so existing declarations keep working. | [Needs module](../../nix/needs.nix) |
| Roots report | Reads evaluated NixOS hosts, including `systemd-nix` units, and Python, Go and JavaScript code, then lists unexplained roots, a needs tree and newly added roots. | [Roots tool](../../tools/playbook-roots/) |
| Workarounds skill | Guides declaring an entry, writing an obsolescence predicate and probe, and acting on warnings. | [Workarounds skill](../../skills/playbook-workarounds/) |

## Dated workarounds

A workaround carries its own expiry, so remaining debt announces itself.

- **What goes in:** reason, upstream link, review date, what breaks, removal steps, optional predicate, probe and kept need.
- **What comes out:** quiet builds while needed; past date or true predicate, warnings name files and steps; a failed probe reports fixed; invalid dates fail.
- **Who uses it:** anyone building a host, user or flake; warnings give the exact removal edit.
- **What it relies on:** `today` from flake date, `workaroundChecks` for flake-only, `workaroundProbes` for NixOS.
- **What you can change:** every field; delete once upstream fixes it.

## Needs and roots

The dependency graph stops at its edge; a need records why the outside still reaches in.

- **What goes in:** an experience, root names or locations, optional parent, and Kintsugi's optional objectives and alerts.
- **What comes out:** unserved roots, including `systemd-nix` units, lost needs, a needs tree, and added or lost roots from the merge base. A host whose roots and needs cannot be read is named with Nix's error and the option being read, though it may still build.
- **Who uses it:** NixOS VPS review asks the person about added roots and lost needs; review never edits a need. Workarounds and roots read experience, servedBy, at and partOf; nothing in the playbook acts on objectives or alerts.
- **What it relies on:** Git, flake evaluation for hosts, and `vulture`, `deadcode` or `knip` for code.
- **What you can change:** declare beside the serving module, cover roots by location, delete when unused.

## Gaps

| Gap | What it costs you | A way to close it |
| --- | --- | --- |
| New code roots never reach pipeline review as added roots. | `playbook-roots added` compares NixOS hosts only, and only the NixOS VPS template tells review to run it; a new root in Python, Go or JavaScript code passes review unasked. | Extend `playbook-roots added` to compare the code roots the same tool already lists, and add the review instruction to the other templates' pipeline config. |
