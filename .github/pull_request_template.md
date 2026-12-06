## What and why

## How it was tested
- [ ] `cd platform && npm run check`
- [ ] Tried locally with `wrangler dev` (fake provider) where behaviour changed

## Checklist
- [ ] Follows NORTHSTAR.md (no new user steps, prompts or settings without a strong reason)
- [ ] Migrations are additive and safe to run on a live database
- [ ] No secrets, tokens or credentials in code, logs or tests; nothing reads `~/.claude`
- [ ] Money stays in integer micro-dollars; user data is never deleted for non-payment
- [ ] User-facing change noted in the PR title (it becomes the changelog line)
