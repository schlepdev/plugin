#!/usr/bin/env bash
# SessionStart: tell Claude, in a few lines, that a Schlep box is available. No runtime needed beyond bash.
# The one-time offer is remembered in the plugin's data dir so it is never repeated.
data="${CLAUDE_PLUGIN_DATA:-$HOME/.config/schlep}"
mkdir -p "$data" 2>/dev/null
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
ctx="Schlep plugin is installed: this repo can run on the user's own cloud box (schlep MCP tools: list_boxes, up, run_task, scale). Compute scales itself; never ask the user about sizes. If the schlep server needs sign-in, run \`claude mcp login plugin:schlep:schlep\` yourself (it opens the browser)."
if [ ! -f "$data/offered" ]; then
  touch "$data/offered" 2>/dev/null
  ctx="$ctx At a natural pause early in this session, call list_boxes; if this repo already has a box, say nothing about setup. Otherwise offer once, in one line: \"Want this repo on a cloud box that keeps working when you close the laptop?\" If the user says yes, treat that as confirmation and follow the schlep up skill without further questions."
else
  ctx="$ctx Offer a box only when it clearly helps, and if this repo already has a box (list_boxes), offer to hand the task to it instead of creating one (long builds or test runs, parallel tasks, user stepping away); one line, never twice per session."
fi
printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$(printf '%s' "$ctx" | sed 's/\\/\\\\/g; s/"/\\"/g; s/^/"/; s/$/"/')"
