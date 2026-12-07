# Schlep plugin

Read [NORTHSTAR.md](NORTHSTAR.md) first. Its rules decide trade-offs in this repo.

- The `schlep` Claude Code plugin and its marketplace: `.claude-plugin/` (plugin + marketplace manifests), `skills/`, `hooks/` (bash SessionStart hook), `.mcp.json` (remote MCP at `${SCHLEP_API:-https://app.schlep.dev}/mcp`).
- No local runtime. Anything smart is an MCP tool in `schlepdev/platform` (`src/service.ts` + `src/mcp.ts`); skills stay short and call tools.
- Never touch `~/.claude` or other credentials, never read `.env`.
- Work on a branch and open a PR with a Conventional Commit title; see CONTRIBUTING.md.
- Merging (Blake, 2026-12-06): merge your own PRs once CI is green; `.claude/settings.json` allows it. This repo is public and users install from main, so skill, hook and manifest changes reach users on merge. Never merge a release-please PR; only Blake does.

## Roles

Model economy (Blake 2026-12-06): delegate searches, logs and sweeps to the `scout` agent (Haiku), routine coding, docs and copy to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.

`.claude/skills` has `/pm`, `/marketing`, `/design` and `/engineering` (agents in `.claude/agents`), synced from schlepdev/platform. Work in the role the task needs. All backlog issues live in schlepdev/platform (docs/PRODUCT.md there).
