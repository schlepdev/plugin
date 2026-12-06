---
name: up
description: Create or wake a Schlep cloud box for the current repo in one confirm. Use when the user says schlep up, wants a cloud box, a bigger or persistent machine, or to run Claude Code remotely.
---

# Schlep up

Goal: running box with the fewest user actions. Ask at most one question.

1. If `~/.config/schlep/token` is missing, run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep login` (opens the browser; the user clicks Continue with GitHub and Approve; it returns by itself). Tell the user that is what the browser tab is for. After it succeeds, tell them to run `/mcp` → reconnect schlep if the schlep tools are not available yet; until then use the CLI fallback in step 4.
2. Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep detect --json`. If `saved_config` is present, use it and skip to step 4 unless the user asked for changes.
3. Show one compact summary (repo @ branch, stack, size and why, setup, caches, Docker, env var NAMES only) and ask: "Start this box? (Enter = yes, or tell me what to change)".
4. Create it with the `schlep` MCP tool `up`, passing label, size, repo_url, branch, setup and cache_dirs from the detected or saved values. Fallback if the MCP tools are not connected: `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep up --label <label> [--size <size>]`.
5. Poll `box_stats` every ~10 s (up to 3 min) until `bootstrap` is `ready` or `failed`; on failure use `exec` with `tail -50 ~/.schlep-bootstrap.log` and fix it.
6. First box only: point the user to `/schlep:login` to sign in to Claude Code on the box themselves.

Rules: never read or print secret values or credentials. Never sign in to Claude or GitHub on the user's behalf.
