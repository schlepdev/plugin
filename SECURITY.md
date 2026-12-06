# Security

Report vulnerabilities privately through GitHub's "Report a vulnerability" (Security tab) on this repository. Please don't open public issues for them. We aim to reply within 2 working days.

In scope: the plugin (skills, hooks, MCP config). Report platform issues (app.schlep.dev, console, box scripts) on schlepdev/platform.

Design rules we hold ourselves to:
- Schlep never reads, stores or proxies Claude credentials; users sign in to Claude on their own box.
- Secrets live in Cloudflare Worker secrets and GitHub environment secrets only, never in the repo.
- API, OAuth and box tokens are stored as SHA-256 hashes; OAuth uses PKCE and loopback redirects only.
- Money is an append-only ledger; Stripe webhooks are signature-checked and idempotent.
