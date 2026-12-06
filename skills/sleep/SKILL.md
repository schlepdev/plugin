---
name: sleep
description: Put a Schlep box to sleep to stop compute billing. Disk and files are kept.
---

Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep checkpoint <label> --comment "before sleep"` then `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep sleep <label>` (label defaults to main). Confirm it is sleeping and that files are kept.
