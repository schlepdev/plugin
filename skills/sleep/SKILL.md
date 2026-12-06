---
name: sleep
description: Put a Schlep box to sleep to stop compute billing. Disk, caches and files are kept.
---

Call the `schlep` MCP tools `checkpoint` (comment "before sleep") then `sleep` (label defaults to main). Fallback: `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep checkpoint <label>` and `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep sleep <label>`. Confirm it is sleeping and that files are kept.
