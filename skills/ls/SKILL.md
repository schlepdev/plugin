---
name: ls
description: Show the user's Schlep boxes, their background tasks and remaining credit. Use for "how is my box doing", "is the task done", or schlep ls.
---

Use the `schlep` MCP tools `list_boxes` and `account`. Show a compact table (with when each awake box sleeps: `lease.minutes_left`, or pinned) with the credit balance underneath, plus recent tasks per box from `task_status`. If any box has been running idle, suggest `/schlep:optimize`.
