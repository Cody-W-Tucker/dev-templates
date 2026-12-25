import { readFileSync } from "node:fs"

const HARNESS = "@harness@"
const INTERACTIVE = readFileSync("@interactiveContext@", "utf8").trim()
const DELIVERING = [
  "# Working for the person",
  "",
  "You are the agent delivering changes for the person. These are their instructions.",
].join("\n")

export default function (pi) {
  if (INTERACTIVE && !process.env.NO_MISTAKES_GATE) {
    pi.on("before_agent_start", (event) => ({ systemPrompt: `${event.systemPrompt}\n\n${DELIVERING}\n\n${INTERACTIVE}` }))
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
