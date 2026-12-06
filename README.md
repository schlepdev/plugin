# Schlep

Persistent, pay-as-you-go cloud boxes that run Claude Code, driven from a Claude Code plugin.
Launch plan: https://claude.ai/artifact/6H7dxjNnZKThKsK2dA3fGv

## Install

Paste into Claude Code:

```text
Set me up with Schlep (schlep.dev) so you can run my work on a cloud box: run `claude plugin marketplace add schlepdev/schlep`, `claude plugin install schlep@schlep` and `claude mcp login plugin:schlep:schlep`, then start my first box.
```

Or type it yourself: `/plugin install schlep --marketplace schlepdev/schlep`.

## Layout

| Path | What |
| --- | --- |
| `.claude-plugin/`, `skills/`, `hooks/`, `.mcp.json` | The `schlep` Claude Code plugin: skills, a bash SessionStart hook and the remote MCP server. Nothing to install locally |
| `platform/` | Cloudflare Worker (Hono + D1): MCP with OAuth, REST, repo detection, GitHub sign-in, Stripe prepaid credits, usage metering, self-scaling, Fly Sprites calls |
| `platform/web/` | Console (React + Tailwind + shadcn/ui), served as Worker static assets |

Everything runs on Cloudflare's free tier: Workers (100k requests/day), D1 (5M reads, 100k writes/day), one cron every 5 minutes. Users' boxes run on Fly Sprites, paid from their prepaid credit.

## Run locally

```bash
cd platform && npm i && (cd web && npm i)
npm run build:web
npm run db:migrate:local
npx wrangler dev --test-scheduled          # API + console on :8787, fake box provider
# Point the plugin at it: SCHLEP_API=http://localhost:8787 claude, then /mcp to sign in (dev login, no GitHub app needed)
curl "localhost:8787/__scheduled?cron=*/5+*+*+*+*"   # run metering once
```

Console dev with hot reload: `cd platform/web && npm run dev` (proxies `/v1` and `/auth` to :8787).

Checks: `cd platform && npm run check` (typecheck, lint, tests). Contributing: [CONTRIBUTING.md](CONTRIBUTING.md).

## Deploy

Merges to `main` deploy to staging; release tags deploy to production. See [docs/SDLC.md](docs/SDLC.md) for environments, secrets, rollback and the GitHub settings to switch on. First-time setup per environment (on Blake's Mac, after `wrangler login`):

```bash
cd platform
npx wrangler d1 create schlep-staging --env staging   # and: npx wrangler d1 create schlep --env production
for s in SPRITES_TOKEN STRIPE_SECRET_KEY STRIPE_WEBHOOK_SECRET GITHUB_CLIENT_ID GITHUB_CLIENT_SECRET SESSION_SECRET; do npx wrangler secret put $s --env staging; done
npm run deploy:staging
```

Stripe webhook endpoint: `https://app.schlep.dev/webhooks/stripe`, events `checkout.session.completed` and `payment_intent.succeeded`.

## Compliance rules (from Anthropic's Claude Code legal page)

- Install Claude Code only with the official installer; never modify it or remove sign-in methods.
- Users sign in on the box themselves via Anthropic's flow. The control plane never reads `~/.claude`.
- Bill compute only. Never pay for, resell or proxy Claude usage.
- Say "runs Claude Code" in plain text; never use Claude or Anthropic in our names or logos.
