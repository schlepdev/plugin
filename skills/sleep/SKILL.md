---
name: sleep
description: Put a Schlep box to sleep to stop compute billing. Disk, caches and files are kept.
---

Call the `schlep` MCP tool `sleep` (label defaults to main). It closes the vault and checkpoints the disk itself, so don't call `checkpoint` first. Confirm it is sleeping and that files are kept.
