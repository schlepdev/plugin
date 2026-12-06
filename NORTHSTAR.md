# Schlep north star

**A Claude Code user goes from "I want a bigger, persistent cloud box" to a running, self-managing box in under two minutes and about four clicks, and only ever pays an honest per-minute price for compute.**

**Standing rule: a user interaction exists only if there is no way for it to happen more gracefully or automatically.**

Every change to Schlep is judged against this. If a change adds a step, a click, a config field or a cost the user didn't ask for, it needs a strong reason.

## Rules

1. **Fewest steps wins.** Entry point is one prompt the user pastes into Claude Code (below); Claude installs and sets up everything. Then Claude offers a pre-configured box in chat → "yes" → Continue with GitHub → Approve → `/login` (Anthropic's own) in the box tab that opens next. Nothing to copy, paste or configure; `/schlep:up` exists only as a fallback. Every new prompt, field or flag must remove more friction than it adds. Defaults come from autodetection; the user confirms, never fills in.
2. **Boxes manage themselves.** Caches and disks persist automatically, setup is checkpointed, idle boxes sleep, and `optimize` tells Claude exactly what to prune, resize or sleep. The user should never have to think about volumes, cache paths or regions.
3. **Native, not reinvented.** Use Claude Code's own features on the box: Remote Control (the box shows up in claude.ai/code and the Claude app), `--worktree` for parallel tasks, `--continue`/resume, teleport back to local. Schlep only fills the gaps (local→box hand-off, sleep, billing).
4. **Claude drives the platform.** Every capability is an MCP tool on `/mcp` first, a CLI command second and a console button third. Skills stay short and call tools; the plugin is the product surface.
5. **Cheapest honest pay-as-you-go.** Prepaid credits, OpenRouter style. Per-minute compute, no seats, no minimums, no surprise charges; out of credit stops the box and never deletes data. Prices and margins are shown openly.
6. **Platform on Cloudflare, boxes on Fly.** One Worker (API, MCP, console, webhooks) on D1, on the free tier until revenue pays for Workers Paid. User boxes run on Fly Sprites, created near the user. No other always-on infrastructure.
7. **Compliance is non-negotiable.** Claude Code is installed unmodified with Anthropic's installer. Users sign in to Claude themselves through Anthropic's own flow; Schlep never collects, stores, reads or proxies Claude credentials and never bills for Claude usage. No "Sign in with Claude" (not permitted). Say "runs Claude Code" in plain text only; never use Claude or Anthropic in our names or logos.
8. **Everything is a file Claude can manage.** Infra (`wrangler.jsonc`, migrations), console, plugin, docs and playbooks live in the repo as plain files. No click-ops; anything done in a dashboard is written down here as a script or a step.
9. **Ask before spending or publishing.** Claude never buys domains, upgrades plans, charges cards, sends emails or posts publicly without Blake's explicit go-ahead.

## How we measure it

| Metric | Target |
| --- | --- |
| Time from plugin install to running box (first time) | < 2 minutes |
| User actions on first run | ≤ 5 (install, "yes", GitHub, Approve, `/login`) |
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
Set me up with Schlep (cloud boxes for Claude Code): run `uvx schlep onboard` and follow what it says.
```

`schlep onboard` installs the plugin for future sessions (`claude plugin marketplace add drksci/schlep`, `claude plugin install schlep@schlep`), detects the repo and returns a ready-made offer. The user's only actions are: approve Claude running it (Claude Code's own permission prompt), say yes, GitHub, Approve, `/login`.
Requires the CLI on PyPI as `schlep` (name is free; publishing needs Blake's go-ahead).
