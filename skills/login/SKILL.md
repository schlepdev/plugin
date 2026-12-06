---
name: login
description: Connect Schlep and sign in to Claude Code on a box. Use for first-time setup or when schlep tools say "not signed in".
---

# Schlep login

Two separate sign-ins, both done by the user in official flows:

1. **Schlep account** (if `~/.config/schlep/token` is missing): run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep login`. The browser opens; the user clicks Continue with GitHub, then Approve. Nothing to copy or paste.
2. **Claude Code on the box** (first box only): the user opens a shell on the box and runs `claude`, then `/login`, and completes Anthropic's own sign-in (subscription or API key). Optionally `claude remote-control` to drive the box from claude.ai or the phone.
   Box shell: `schlep shell` (coming in the next release; until then the user can't reach the box shell directly, so tell them it's pending).

Never run the Claude sign-in for the user, never ask for tokens, and never read ~/.claude.
