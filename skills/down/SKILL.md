---
name: down
description: Permanently delete a Schlep box and its disk.
disable-model-invocation: true
---

This deletes the box and all files on it. Ask the user to confirm the label first, then run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep down <label>`.
