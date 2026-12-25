import { readFileSync } from "node:fs"

const HARNESS = "@harness@"
const INTERACTIVE = readFileSync("@interactiveContext@", "utf8").trim()
const PIPELINE_STEP = [
  "# No Mistakes pipeline step",
  "",
  "No Mistakes started you to run one phase of its pipeline. Do only that phase, follow its instructions and the project's coding rules, and return its result.",
  "You have no permission to merge. Never start worktrees, ship, push, merge, stack pull requests or answer gates, even when checks have passed and nothing is open: the run and the agent delivering the change do that. Instructions above about those are not for you.",
].join("\n")
const DELIVERING = [
  "# Working for the person",
  "",
  "No Mistakes did not start you: you are the agent working for the person, not a pipeline step. These instructions from the person apply to you.",
].join("\n")

export default function (pi) {
  const roleContext = process.env.NO_MISTAKES_GATE ? PIPELINE_STEP : INTERACTIVE && `${DELIVERING}\n\n${INTERACTIVE}`
  if (roleContext) {
    pi.on("before_agent_start", (event) => ({ systemPrompt: `${event.systemPrompt}\n\n${roleContext}` }))
  }

  pi.on("agent_before_settle", async (event, ctx) => {
    const result = await pi.exec(HARNESS, ["turn", "--hook=text", ctx.cwd], { timeout: 300_000 })
    if (result.code !== 1 || !result.stdout.trim()) return
    return {
      entries: [
        ...event.entries,
        { type: "custom_message", customType: "playbook", content: result.stdout.trim(), display: true },
      ],
      continue: true,
    }
  })
}
