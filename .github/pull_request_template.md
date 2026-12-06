## What and why

## How it was tested
- [ ] Installed locally with `claude plugin marketplace add ./` and tried the changed skill or hook
- [ ] CI plugin checks pass (manifests, shellcheck, hook output)

## Checklist
- [ ] Follows NORTHSTAR.md (no new user steps, prompts or settings without a strong reason)
- [ ] Skills stay short and call MCP tools; anything smart lives in schlepdev/platform
- [ ] Nothing reads `~/.claude`, `.env` or other secrets
- [ ] User-facing change noted in the PR title (it becomes the changelog line)
