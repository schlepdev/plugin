---
name: optimize
description: Tune a Schlep box for cost and speed. Use when the user asks to optimise, clean up, save money, or after a long session on a box.
---

# Schlep optimise

1. Call the `schlep` MCP tool `optimize` (label defaults to main). It returns live stats and a list of advice items with an action, why, optional command and savings.
2. Show the advice as a short table. Recommend, don't lecture.
3. Apply only what the user accepts:
   - prune caches / free disk: `checkpoint` first (comment "before cleanup"), then `exec` the given command.
   - compute: call `scale` yourself to lower the ceiling on a quiet box or raise it for heavy work; billing follows actual use either way.
   - checkpoint and sleep: `checkpoint` then `sleep`.
   - fix setup: read the log via `exec` and propose a fix to `.schlep.toml`.
4. Report what changed and the expected saving per running hour.
