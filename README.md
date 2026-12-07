# Schlep plugin

The Claude Code plugin for [Schlep](https://schlep.dev): persistent, pay-as-you-go cloud boxes that run Claude Code. Nothing to install locally; the plugin is skills, a SessionStart hook and a remote MCP server.

## Install

Paste into Claude Code:

```text
Set me up with Schlep (schlep.dev) so you can run my work on a cloud box: run `claude plugin marketplace add schlepdev/plugin && claude plugin install schlep@schlep`, then follow its schlep skill (`~/.claude/plugins/cache/schlep/schlep/*/skills/schlep/SKILL.md`) to sign me in and start my first box.
```

Works the same in a cloud session at claude.ai/code: sign-in is a link you approve (no browser needed on that machine), and the box starts without restarting the session. To have Schlep in every cloud session, add the marketplace `schlepdev/plugin` once at [claude.ai/customize/plugins](https://claude.ai/customize/plugins).

Or type it yourself: `/plugin marketplace add schlepdev/plugin`, then `/plugin install schlep@schlep`, then `/schlep`.

## Layout

| Path | What |
| --- | --- |
| `.claude-plugin/` | Plugin and marketplace manifests |
| `skills/` | `schlep` (entry: set up, sign in, start), `up`, `ls`, `sleep`, `optimize`, `handoff`, `down` |
| `scripts/` | `schlep.sh` (device sign-in, tool calls without a session restart, MCP headersHelper), `schlep-key.sh` (vault key), `schlep-file.sh` (encrypted transfer) |
| `hooks/` | Bash SessionStart hook that offers a box once |
| `.mcp.json` | Remote MCP server at app.schlep.dev: uses the device sign-in key when there is one, otherwise Claude Code's own OAuth |
| `assets/` | Logo files |

The platform behind it is [schlepdev/platform](https://github.com/schlepdev/platform); the site is [schlepdev/web](https://github.com/schlepdev/web).

## Licence

MIT. See [LICENSE](LICENSE). Schlep is an independent product and is not affiliated with or endorsed by Anthropic.
