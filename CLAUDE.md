# Schlep

Read [NORTHSTAR.md](NORTHSTAR.md) first. Its rules decide trade-offs in this repo.

- TypeScript (`platform/`): Cloudflare Worker with REST `/v1`, MCP `/mcp` with OAuth (Claude Code signs itself in), repo detection, Stripe credits, cron metering; console in `platform/web` (React + shadcn). Check: `cd platform && npm run check`.
- Plugin: `.claude-plugin/`, `skills/`, `.mcp.json`, `hooks/` (bash). No local runtime: anything smart runs in the Worker.
- New capability: add it to `platform/src/service.ts`, expose it as an MCP tool in `mcp.ts`, then REST and console if useful.
- Money is integer micro-dollars. Never delete user data for non-payment.
- Never touch `~/.claude` or other credentials on boxes, never modify the Claude Code install.
- Work on a branch and open a PR with a Conventional Commit title; see CONTRIBUTING.md and docs/SDLC.md. Migrations are additive only.
