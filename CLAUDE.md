# Schlep

Read [NORTHSTAR.md](NORTHSTAR.md) first. Its rules decide trade-offs in this repo.

- Python (`src/schlep/`): CLI and autodetect, run by the plugin on the user's machine. Test: `pytest`.
- TypeScript (`platform/`): Cloudflare Worker with REST `/v1`, MCP `/mcp`, device sign-in, Stripe credits, cron metering; console in `platform/web` (React + shadcn). Test: `cd platform && npx tsc --noEmit && npm test`.
- Plugin: `.claude-plugin/`, `skills/`, `.mcp.json`, `hooks/`.
- New capability: add it to `platform/src/service.ts`, expose it as an MCP tool in `mcp.ts`, then REST and console if useful.
- Money is integer micro-dollars. Never delete user data for non-payment.
- Never touch `~/.claude` or other credentials on boxes, never modify the Claude Code install.
