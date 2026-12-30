import { readFileSync } from "node:fs"
import { resolve } from "node:path"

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

  pi.on("tool_result", async (event, ctx) => {
    if (event.isError || !["edit", "write"].includes(event.toolName) || !event.input?.path) return
    const { stdout } = await pi.exec(HARNESS, ["edit", "--nib", "--hook=text", resolve(ctx.cwd, event.input.path)], { timeout: 30_000 })
    if (!stdout.trim()) return
    return { content: [...event.content, { type: "text", text: `\n${stdout.trim()}` }] }
  })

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
