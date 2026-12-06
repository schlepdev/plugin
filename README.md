# Schlep

Persistent, pay-as-you-go cloud boxes that run Claude Code, driven from a Claude Code plugin.
Launch plan: https://claude.ai/artifact/6H7dxjNnZKThKsK2dA3fGv

## Layout

| Path | What |
| --- | --- |
| `.claude-plugin/`, `skills/` | The `schlep` Claude Code plugin (`/schlep:up`, `ls`, `login`, `sleep`, `down`) |
| `src/schlep/detect.py` | Autodetects repo, stack, setup, tests, Docker, env var names; picks a box size |
| `src/schlep/cli.py` | `schlep` CLI the skills call |
| `platform/` | Cloudflare Worker (Hono + D1): API, GitHub sign-in, Stripe prepaid credits, cron metering, Fly Sprites calls |
| `platform/web/` | Console (React + Tailwind + shadcn/ui), served as Worker static assets |

Everything runs on Cloudflare's free tier: Workers (100k requests/day), D1 (5M reads, 100k writes/day), one cron every 5 minutes. Users' boxes run on Fly Sprites, paid from their prepaid credit.

## Run locally

```bash
uv venv && uv pip install -e '.[dev]'      # CLI + detect
cd platform && npm i && (cd web && npm i)
npm run build:web
npm run db:migrate:local
npx wrangler dev --test-scheduled          # API + console on :8787, fake box provider
# open http://localhost:8787/auth/dev?login=me, create a key under API keys, then:
export SCHLEP_API=http://localhost:8787 SCHLEP_TOKEN=<key>
schlep detect && schlep up
curl "localhost:8787/__scheduled?cron=*/5+*+*+*+*"   # run metering once
```

Console dev with hot reload: `cd platform/web && npm run dev` (proxies `/v1` and `/auth` to :8787).

Tests: `pytest` (CLI, detect) and `cd platform && npm test && npx tsc --noEmit`.

## Deploy (once accounts exist)

```bash
cd platform
npx wrangler d1 create schlep            # paste database_id into wrangler.jsonc
npm run db:migrate
for s in SPRITES_TOKEN STRIPE_SECRET_KEY STRIPE_WEBHOOK_SECRET GITHUB_CLIENT_ID GITHUB_CLIENT_SECRET SESSION_SECRET; do npx wrangler secret put $s; done
# set vars: PROVIDER=sprites, PUBLIC_URL=https://app.schlep.dev, DEV_LOGIN=0
npm run deploy
```

Stripe webhook endpoint: `https://app.schlep.dev/webhooks/stripe`, events `checkout.session.completed` and `payment_intent.succeeded`.

## Compliance rules (from Anthropic's Claude Code legal page)

- Install Claude Code only with the official installer; never modify it or remove sign-in methods.
- Users sign in on the box themselves via Anthropic's flow. The control plane never reads `~/.claude`.
- Bill compute only. Never pay for, resell or proxy Claude usage.
- Say "runs Claude Code" in plain text; never use Claude or Anthropic in our names or logos.
