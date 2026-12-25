const HARNESS = "@harness@"
const PIPELINE_STEP = [
  "# No Mistakes pipeline step",
  "",
  "No Mistakes started you to run one phase of its pipeline. Do only that phase, follow its instructions and the project's coding rules, and return its result.",
  "Instructions above about starting worktrees, shipping, merging, stacking pull requests or answering gates, including any standing permission to merge, are for the agent delivering the change, not for you.",
].join("\n")

export default function (pi) {
  if (process.env.NO_MISTAKES_GATE) {
    pi.on("before_agent_start", (event) => ({ systemPrompt: `${event.systemPrompt}\n\n${PIPELINE_STEP}` }))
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
