# Schlep plugin

Read [NORTHSTAR.md](NORTHSTAR.md) first. Its rules decide trade-offs in this repo.

- The `schlep` Claude Code plugin and its marketplace: `.claude-plugin/` (plugin + marketplace manifests), `skills/`, `hooks/` (bash SessionStart hook), `.mcp.json` (remote MCP at `${SCHLEP_API:-https://app.schlep.dev}/mcp`).
- No local runtime. Anything smart is an MCP tool in `schlepdev/platform` (`src/service.ts` + `src/mcp.ts`); skills stay short and call tools.
- Never touch `~/.claude` or other credentials, never read `.env`.
- Work on a branch and open a PR with a Conventional Commit title; see CONTRIBUTING.md.

## Roles

`.claude/skills` has `/pm`, `/marketing`, `/design` and `/engineering` (agents in `.claude/agents`), synced from schlepdev/platform. Work in the role the task needs. All backlog issues live in schlepdev/platform (docs/PRODUCT.md there).
