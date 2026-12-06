---
name: up
description: Create or wake a Schlep cloud box for the current repo. Autodetects the stack and picks sizes and setup, then asks the user to confirm. Use when the user says schlep up, wants a cloud box, or wants to run Claude Code remotely.
---

# Schlep up

1. Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep detect --json` in the repo root.
2. Show the user a short summary table: repo and branch, stack, box size with the reasons, setup commands, test command, Docker services, and env var NAMES (never values).
   If a saved `.schlep.toml` exists, say its values win and skip straight to step 4 unless the user asked to change something.
3. Ask one question: "Create this box? (Enter to accept, or tell me what to change)". Accept edits to size (standard, large, xl), setup commands or branch.
4. Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep up --label <label> [--size <size>]`. Label defaults to `main`.
5. When it returns, tell the user the box is running and the next step: `/schlep:login` to sign in to Claude Code and GitHub on the box (first time only).

Rules: never print or read secret values. Never sign in to Claude on the user's behalf.
