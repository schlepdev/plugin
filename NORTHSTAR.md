# Schlep north star

**A Claude Code user goes from "I want a bigger, persistent cloud box" to a running, self-managing box in under two minutes and about four clicks, never picks a machine size, and only ever pays for the CPU and memory it actually uses.**

**Standing rule: a user interaction exists only if there is no way for it to happen more gracefully or automatically.**

Every change to Schlep is judged against this. If a change adds a step, a click, a config field or a cost the user didn't ask for, it needs a strong reason.

## Rules

1. **Fewest steps wins.** Entry point is one prompt the user pastes into Claude Code (below); Claude installs and sets up everything. Claude installs the plugin and signs in to Schlep itself (MCP OAuth: one "Continue with GitHub"), offers a pre-configured box → "yes" → `/login` (Anthropic's own) in the box tab that opens. Nothing to copy, paste or configure; `/schlep:up` exists only as a fallback. Every new prompt, field or flag must remove more friction than it adds. Defaults come from autodetection; the user confirms, never fills in.
2. **Boxes manage themselves.** Caches and disks persist automatically, setup is checkpointed, idle boxes sleep, and `optimize` tells Claude exactly what to prune or sleep, and Claude sizes the box (`scale`) and sets its lifecycle (`lifecycle`: idle sleep, stay awake for long jobs, checkpoint before sleep) itself; only deleting data is the user's call; billing follows actual CPU and memory used. The user should never have to think about volumes, cache paths or regions.
3. **Native, not reinvented.** Use Claude Code's own features on the box: Remote Control (the box shows up in claude.ai/code and the Claude app), `--worktree` for parallel tasks, `--continue`/resume, teleport back to local. Schlep only fills the gaps (local→box hand-off, sleep, billing).
4. **Claude drives the platform.** Every capability is an MCP tool on `/mcp` first and a console button second. There is no local CLI or runtime: the plugin is skills, a bash hook and a remote MCP server, all in TypeScript or plain files. Skills stay short and call tools.
5. **Cheapest honest pay-as-you-go.** Prepaid credits, OpenRouter style. Billed on CPU and memory actually used, measured on the box every 5 minutes. No sizes, seats or minimums; Claude raises and lowers the box's ceiling itself, and a ceiling is refused if credit can't cover 2 hours of it; out of credit stops the box. Starter (free) boxes are transient: work is autosaved and pushed to git, and the box is removed an hour after it sleeps or its credit runs out. A paid box is never deleted for non-payment without at least 24 hours of notice (email and the plugin) with a one-click top-up, and an autosave push first. Prices and margins are shown openly.
6. **Platform on Cloudflare, boxes on Fly.** One Worker (API, MCP, console, webhooks) on D1, on the free tier until revenue pays for Workers Paid, and the code itself keeps us there: it tracks daily usage against every free limit and sheds optional work before any limit is reached (docs/FREE-TIER.md). User boxes run on Fly Machines: one Fly app per user on its own private network, each box placed in the Fly region nearest the user, billed by size × awake seconds read from Fly's API (never from inside the box). Sprites stays available behind the same provider interface. No other always-on infrastructure.
7. **Compliance is non-negotiable.** Claude Code is installed unmodified with Anthropic's installer. Users sign in to Claude themselves through Anthropic's own flow; Schlep never collects, stores, reads or proxies Claude credentials and never bills for Claude usage. No "Sign in with Claude" (not permitted). Say "runs Claude Code" in plain text only; never use Claude or Anthropic in our names or logos.
8. **Everything is a file Claude can manage.** Infra (`wrangler.jsonc`, migrations), console, plugin, docs and playbooks live in the repo as plain files. No click-ops; anything done in a dashboard is written down here as a script or a step.
9. **Ask before spending or publishing.** Claude never buys domains, upgrades plans, charges cards, sends emails or posts publicly without Blake's explicit go-ahead.
10. **Users' data is theirs, encrypted with their keys.** Box disks, checkpoints, file transfers, share links and app secrets are encrypted with keys held on the user's devices. Commands, terminals and task traffic are end to end between the user and their box. Schlep runs only fixed, published lifecycle scripts and sees only the metadata it needs to run and bill. A feature that needs to read user content is redesigned, not exempted. Details: docs/SECURITY-MODEL.md in schlepdev/platform.

## How we measure it

| Metric | Target |
| --- | --- |
| Time from plugin install to running box (first time) | < 2 minutes |
| User actions on first run | ≤ 4 (paste prompt, approve Claude's commands, GitHub, `/login`) |
| User actions on later runs | 1 ("yes" to a hand-off offer) |
| Platform cost before revenue | $0 / month (Cloudflare free tier) |
| Compute margin | Shown openly; never billed while a box sleeps |

## Works with Claude Code

| Feature | On a Schlep box |
| --- | --- |
| Remote Control (`/rc`, claude.ai/code, Claude app) | Native: box runs `claude remote-control --spawn worktree`, listed as "<repo> on schlep" |
| Worktrees | Native: every background task runs in its own `--worktree` |
| Resume / `--continue` | Native: transcripts live on the persistent disk |
| Teleport | Back to local via the task's pushed branch; `claude --teleport` on Remote Control sessions to be verified |
| Local → box hand-off | Schlep `run_task` (Claude Code has no native local→remote teleport) |

## The copy-paste start

```text
Set me up with Schlep (schlep.dev) so you can run my work on a cloud box: run `claude plugin marketplace add schlepdev/plugin && claude plugin install schlep@schlep`, then follow its schlep skill (`~/.claude/plugins/cache/schlep/schlep/*/skills/schlep/SKILL.md`) to sign me in and start my first box.
```

Needs nothing but Claude Code: no Python, Node or uvx. The login opens one browser tab (Continue with GitHub; returning users skip it). If Claude Code asks to reload plugins, `/reload-plugins --force` once. Then the `up` skill detects the repo (server side), starts the box and opens its terminal for the user's own `/login` to Claude.
