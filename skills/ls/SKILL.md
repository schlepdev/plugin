---
name: ls
description: List the user's Schlep boxes with status, size and repo, plus remaining credit.
---

Use the `schlep` MCP tools `list_boxes` and `account` (fallback: `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep ls` and `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep me`). Show a compact table with the credit balance underneath. If any box has been running idle, suggest `/schlep:optimize`.
