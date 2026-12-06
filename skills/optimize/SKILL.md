---
name: optimize
description: Tune a Schlep box for cost and speed. Use when the user asks to optimise, clean up, save money, or after a long session on a box.
---

# Schlep optimise

1. Call the `schlep` MCP tool `optimize` (label defaults to main). It returns live stats and a list of advice items with an action, why, optional command and savings.
2. Show the advice as a short table. Recommend, don't lecture.
3. Apply only what the user accepts:
   - prune caches / free disk: `checkpoint` first (comment "before cleanup"), then `exec` the given command.
   - compute: the box is billed for its size every second it's awake, so call `scale` yourself to shrink a box that sits mostly idle and grow it only for heavy work. A new size applies on the next wake.
   - sleep: call `sleep` (it closes the vault and checkpoints by itself).
   - fix setup: read the log via `exec` and propose a fix to `.schlep.toml`.
4. Report what changed and the expected saving per running hour.
