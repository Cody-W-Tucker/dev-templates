import { execFile } from "node:child_process"
import { resolve as resolvePath } from "node:path"

const HARNESS = "@harness@"
const RATCHET = "@ratchet@"

function ratchet(command, directory) {
  const payload = JSON.stringify({ tool_name: "Bash", tool_input: { command }, cwd: directory })
  return new Promise((resolve) => {
    const child = execFile(RATCHET, ["hook", "PreToolUse", "--harness", "claude"], { cwd: directory, timeout: 5_000 }, (error, stdout) => {
      if (error) console.error(`[playbook] ratchet: ${error.message}`)
      try {
        resolve(JSON.parse(stdout).hookSpecificOutput ?? {})
      } catch {
        resolve({})
      }
    })
    child.stdin.end(payload)
  })
}

function check(directory) {
  return new Promise((resolve) => {
    execFile(HARNESS, ["turn", "--hook=text", directory], { timeout: 300_000, maxBuffer: 1 << 20 }, (error, stdout) => {
      if (error && error.code !== 1) console.error(`[playbook] ${error.message}`)
      resolve(error?.code === 1 ? stdout.trim() : "")
    })
  })
}

function diagnose(files) {
  return new Promise((resolve) => {
    execFile(HARNESS, ["edit", "--hook=text", ...files], { timeout: 30_000, maxBuffer: 1 << 20 }, (error, stdout) => {
      if (error) console.error(`[playbook] ${error.message}`)
      resolve(stdout.trim())
    })
  })
}

async function setup(ctx) {
  await ctx.tool.hook("execute.after", async (event) => {
    if (event.status !== "completed" || !["edit", "write", "patch"].includes(event.tool)) return
    const changed = event.result.metadata?.files?.map(({ file }) => file) ?? [event.input?.path]
    const files = changed.filter(Boolean).map((file) => resolvePath(ctx.location?.directory ?? ".", file))
    const report = files.length ? await diagnose(files) : ""
    if (!report) return
    const { content = [] } = event.result
    const parts = typeof content === "string" ? [{ type: "text", text: content }] : content
    event.result = { ...event.result, content: [...parts, { type: "text", text: `\n${report}` }] }
  })

  await ctx.permission.hook("evaluate", async (event) => {
    if (event.action !== "shell" || event.effect === "deny") return
    const directory = ctx.location?.directory
    for (const command of event.resources) {
      const { permissionDecision, permissionDecisionReason } = await ratchet(command.replace(/(^|[^\w"'./=:\\<>-])["'\\]?(?:[^\s;&|"']+\/)?["']?rtk["']?(?![\w./=-])/g, "$1"), directory)
      if (permissionDecision === "deny") {
        event.effect = "deny"
        event.message = permissionDecisionReason
        break
      }
      if (permissionDecision === "ask" && event.effect !== "ask") {
        event.effect = "ask"
        event.message = permissionDecisionReason
      }
    }
  })

  const stop = new AbortController()
  const loop = (async () => {
    const events = ctx.event.subscribe({ types: ["session.execution.succeeded"], signal: stop.signal })
    for await (const event of events) {
      const sessionID = event.data?.sessionID
      if (!sessionID) continue
      try {
        const session = await ctx.session.get({ sessionID })
        if (!session || session.parentID) continue
        const directory = session.location?.directory || ctx.location?.directory
        if (directory !== ctx.location?.directory) continue
        const report = await check(directory)
        if (report) await ctx.session.prompt({ sessionID, text: report })
      } catch (error) {
        console.error(`[playbook] ${error?.message || error}`)
      }
    }
  })().catch(() => {})

  return async () => {
    stop.abort()
    await loop
  }
}

export default { id: "playbook", setup }
