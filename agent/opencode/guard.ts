import { Plugin } from "@opencode/plugin"
import { spawnSync } from "node:child_process"
import { realpathSync } from "node:fs"
import { dirname, join } from "node:path"
import { fileURLToPath } from "node:url"

// The plugin is symlinked into ~/.config/opencode/plugins/, so resolve the
// real path to find agent/hooks next to agent/opencode.
const here = realpathSync(fileURLToPath(import.meta.url))
const hooks = join(dirname(here), "..", "hooks")

function check(script: string, command: string): string | null {
  const result = spawnSync("sh", [join(hooks, script)], {
    input: JSON.stringify({ tool_input: { command } }),
    encoding: "utf8",
  })
  if (result.status === 2) {
    return (result.stderr || "Blocked by agent policy").trim()
  }
  return null
}

export default Plugin.define({
  id: "my-skills.guard",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", (event) => {
      if (event.tool !== "bash" && event.tool !== "shell") return

      const command = (event.input as { command?: unknown } | undefined)?.command
      if (typeof command !== "string") return

      for (const script of ["block-attribution.sh", "protect-env.sh"]) {
        const reason = check(script, command)
        if (reason) throw new Error(reason)
      }
    })
  },
})
