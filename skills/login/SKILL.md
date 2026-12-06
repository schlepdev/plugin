---
name: login
description: First-time sign-in on a Schlep box. Opens a shell so the user signs in to Claude Code and GitHub themselves.
---

# Schlep login

Tell the user to run these themselves, in their own terminal, because sign-in must go through Anthropic's and GitHub's own flows and Schlep never handles the credentials:

```
fly sprites console <box name from `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep ls`>
claude          # then /login, choose subscription or API key
gh auth login   # for private repos
claude remote-control   # optional: drive the box from claude.ai or the mobile app
```

Do not run these commands for the user and do not ask for tokens or passwords.
