# How Schlep is built and shipped

| Stage | Where | Gate |
| --- | --- | --- |
| Develop | feature branch, `wrangler dev` with the fake box provider | `npm run check` |
| Review | pull request | CI green, CodeQL clean, code owner approval, Conventional Commit title |
| Staging | `schlep-staging` Worker + `schlep-staging` D1, deployed on every merge to `main` | migrations apply, `/healthz` smoke test |
| Release | release-please PR (version bump + CHANGELOG) | owner merges it, creating tag `vX.Y.Z` |
| Production | `schlep` Worker on app.schlep.dev + `schlep` D1, deployed from the tag | required reviewer on the `production` environment |
| Rollback | `npx wrangler rollback --env production` (code) and D1 Time Travel (data, 30 days) | owner |

Plugin releases ride the same tags: users get updates through `claude plugin marketplace update`.

## Environments and secrets

| Name | Lives in | Staging | Production |
| --- | --- | --- | --- |
| `CLOUDFLARE_API_TOKEN` | GitHub environment secret | Workers + D1 edit, Schlep account only | same, separate token |
| `CLOUDFLARE_ACCOUNT_ID`, `PUBLIC_URL` | GitHub environment variables | staging account/URL | app.schlep.dev |
| `SPRITES_TOKEN` | Worker secret (`wrangler secret put --env`) | separate Fly org or token | production token |
| `STRIPE_SECRET_KEY`, `STRIPE_WEBHOOK_SECRET` | Worker secret | Stripe test mode | Stripe live mode |
| `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET` | Worker secret | separate OAuth app (staging callback) | production OAuth app |
| `SESSION_SECRET` | Worker secret | random 32 bytes | different random 32 bytes |

Blake enters every secret himself (GitHub settings page or `wrangler secret put` on his Mac). Claude never reads or prints them.

## GitHub settings to switch on (Blake, once the repo exists)

1. **Branch protection on `main`** (Settings, Rules, new branch ruleset): require a pull request with 1 approval and code-owner review, dismiss stale approvals, require status checks `Platform (typecheck, lint, test, build)`, `Plugin (manifests, hooks)`, `analyze` and `conventional`, require branches up to date, require linear history, block force pushes and deletions.
2. **Merge options** (Settings, General): allow squash merging only, default message "Pull request title", auto-delete head branches.
3. **Environments** (Settings, Environments): create `staging` (deploy from `main` only) and `production` (deploy from tags `v*` only, required reviewer: you). Add the secrets and variables above to each.
4. **Security** (Settings, Code security): turn on Dependabot alerts and security updates, secret scanning with push protection, private vulnerability reporting, and CodeQL (the workflow is already in the repo).
5. **Actions** (Settings, Actions, General): allow GitHub Actions to create pull requests (for release-please), and set workflow permissions to read-only by default.
6. Optional: a fine-grained `RELEASE_PLEASE_TOKEN` (contents + pull requests write on this repo) so release PRs trigger CI.
