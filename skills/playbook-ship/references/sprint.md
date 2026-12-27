# Sprint

A sprint delivers a multi-part or cross-repo goal as one pull request from `sprint/<goal>` into the default branch, built from part pull requests that merge into the sprint branch as each part lands. The main agent is the orchestrator; each part of the sprint goes to its own subagent.

## Orchestrator

1. Start the sprint with `project sprint start <goal>`, where `<goal>` is lowercase-hyphenated. It creates and pushes `sprint/<goal>` on origin from the latest default branch. It creates no local sprint branch, so rerunning an interrupted start is safe.
2. Split the goal into parts, each small enough for one subagent to own end to end. Start independent parts in parallel, and start a dependent part only after the part it needs has landed. Parts stay on their sprint branch: `project stack restack` refuses them.
3. Brief each part's subagent with its part, its worktree command `project start --sprint <goal> <part>` (which creates `part/<goal>/<part>` from the latest `origin/sprint/<goal>` with its own worktree and records the sprint as its base), the instruction to ship and babysit its own run to landing, and the requirement to report what landed, what was verified and what is open.
4. Parts land in `sprint/<goal>` as soon as they reach checks-passed, without asking the person. The orchestrator is the only agent that talks to the person or touches the default branch: when a part brings an `ask-user` finding to it, relay that finding to the person and brief the person's answer back to the part, rather than answering it itself, apart from the automatic `test` gate approval `ship.md` allows.
5. Track the parts with `project sprint status <goal>`, which lists each part's branch, pull request and state.
6. Decide the goal is met when every part the goal needs has landed in `sprint/<goal>` and their work together delivers what the person asked for. Then run `project sprint ship <goal>`. Before submitting, it lists on stderr any parts that are not merged, then continues. When the part list cannot be read, it warns that the list may be incomplete and still continues. It opens the one pull request from `sprint/<goal>` into the default branch with the full pipeline, so lint runs here once; its intent lists the merged parts in the submitted head. A merged part that landed after the branch was synced is named on stderr and left out; sync and run `project sprint ship <goal>` again to include it. The intent states that decisions already answered on part pull requests, including roots and needs raised by review, are settled.
7. The sprint pull request waits for the person's review and authorization. Bring its `ask-user` findings to the person, give the person the review link `project status` prints at checks-passed, and merge it with the `project finish` command from `project status` only when the person authorizes it.

## Subagent

Each subagent owns one part end to end, in its own worktree:

1. Work in the worktree `project start --sprint <goal> <part>` creates, and commit there.
2. Run `project ship` with the intent for your part. It runs the light steps (review, test, document, push, pr, ci) with the part's pull request targeting `sprint/<goal>`; lint runs once, on the sprint pull request. Repository gates still run on every part, so keep heavy work in lint.
3. Answer your run's fix gates and read every commit the pipeline adds. Only the orchestrator talks to the person and touches the default branch: bring any `ask-user` finding to it. If a wait expires, reattach with `project ship` and no arguments. Stay with the run until the part lands.
4. When the part reaches checks-passed, run the `project finish <PR> <sha>` command `project status` prints. Parts merge into `sprint/<goal>` without asking the person.
5. Report what landed, what was verified and what is open.
