import { execFile } from "node:child_process"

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

async function setup(ctx) {
  await ctx.permission.hook("evaluate", async (event) => {
    if (event.action !== "shell" || event.effect === "deny") return
    const directory = ctx.location?.directory
    let reasonFor = null
    for (const command of event.resources) {
      const { permissionDecision, permissionDecisionReason } = await ratchet(command.replace(/(^|[;&|\n(!]|\b(?:then|do|else|elif|if|while|until|command|exec|builtin|time)\s+|\{\s*)(\s*(?:[A-Za-z_][A-Za-z0-9_]*\+?=[^\s]*\s+)*)rtk\s+/g, "$1$2"), directory)
      if (permissionDecision !== "ask" && permissionDecision !== "deny") continue
      if (event.effect !== permissionDecision) {
        if (event.effect === "deny") continue
        event.effect = permissionDecision
        reasonFor = null
      }
      if (!reasonFor && permissionDecisionReason) {
        event.message = permissionDecisionReason
        reasonFor = permissionDecision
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
