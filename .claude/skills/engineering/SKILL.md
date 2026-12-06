---
name: engineering
description: Engineering for Schlep. Use to build a feature, fix a bug, review a PR or diff, harden security, or ship a change through CI. Modes - build, review, ship, security.
argument-hint: "[build <issue> | review <pr> | ship | security]"
---

# Engineering

Read the repo's CLAUDE.md, NORTHSTAR.md and, in schlepdev/platform, `docs/CONVENTIONS.md`, `docs/SECURITY-MODEL.md` and `docs/SDLC.md`.

## Modes

**build** `<issue>`:
1. Read the issue's acceptance criteria. If there are none, write them on the issue first (pm spec).
2. Platform order: `src/service.ts`, then the MCP tool in `src/mcp.ts`, then REST and console if useful. A new MCP tool usually needs a skill change in schlepdev/plugin: open that PR too.
3. Tests next to the change. Run `npm run check` (platform, web) or the repo's check.
4. Keep API, DB, MCP and box files agent-neutral; product names only in `src/agents.ts`, user copy and the plugin.

**review** `<pr>`: look for correctness, then the house rules:
- No code path that lets the platform read user content; operator actions on boxes are fixed, published scripts.
- Nothing reads, copies or execs against `~/.claude` or other credentials; the agent install is unmodified.
- Money is integer micro-dollars; never delete user data for non-payment.
- Migrations are additive only.
- Billing never depends on anything inside the user's box.
- No new user step, prompt or setting without a reason in the PR.

**ship**: branch, Conventional Commit PR title (`feat(platform): ...`), fill the PR template, link the issue (`Closes schlepdev/platform#N`). Then drive it to merged yourself (Blake, 2026-12-06: "automate any PRs and other work, do not bug me"): fix red CI, answer review bots, and squash-merge as soon as CI is green, in all three repos. Never ask Blake to merge. See "Autonomy" in docs/PRODUCT.md for the few exceptions and what to do if a merge is blocked.

**security**: walk the change against `docs/SECURITY-MODEL.md`: what new data the platform sees, who holds the key, what an operator could do. Anything that needs to read user content is redesigned, not exempted.

Keep it a proof of concept that is production-safe: the smallest change that meets the criteria, no speculative abstraction.

## Model economy

Delegate searches, log reading and sweeps to the `scout` agent (Haiku) and routine edits to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.
