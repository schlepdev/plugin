# Schlep plugin

The Claude Code plugin for [Schlep](https://schlep.dev): persistent, pay-as-you-go cloud boxes that run Claude Code. Nothing to install locally; the plugin is skills, a SessionStart hook and a remote MCP server.

## Install

Paste into Claude Code:

```text
Set me up with Schlep (schlep.dev) so you can run my work on a cloud box: run `claude plugin marketplace add schlepdev/plugin && claude plugin install schlep@schlep && claude mcp login plugin:schlep:schlep`, then start my first box.
```

Or type it yourself: `/plugin marketplace add schlepdev/plugin`, then `/plugin install schlep@schlep`.

## Layout

| Path | What |
| --- | --- |
| `.claude-plugin/` | Plugin and marketplace manifests |
| `skills/` | `up`, `ls`, `sleep`, `optimize`, `handoff`, `down` |
| `hooks/` | Bash SessionStart hook that offers a box once |
| `.mcp.json` | Remote MCP server at app.schlep.dev (OAuth, Claude Code signs itself in) |
| `assets/` | Logo files |

The platform behind it is [schlepdev/platform](https://github.com/schlepdev/platform); the site is [schlepdev/web](https://github.com/schlepdev/web).

## Licence

MIT. See [LICENSE](LICENSE). Schlep is an independent product and is not affiliated with or endorsed by Anthropic.
