# Contributing

Read [NORTHSTAR.md](NORTHSTAR.md) first; it decides trade-offs.

## Flow

1. Branch from `main` (`feat/...`, `fix/...`). Never push to `main` directly; it is protected.
2. Open a pull request. The title must follow [Conventional Commits](https://www.conventionalcommits.org) (`feat(platform): ...`, `fix(plugin): ...`); it becomes the squash commit and the changelog line. `feat` bumps minor, `fix` bumps patch, `!` marks a breaking change.
3. CI must pass (typecheck, lint, tests, console build, wrangler dry-run, migrations, plugin checks, CodeQL) and a code owner must approve.
4. Squash-merge. `main` deploys to staging automatically.
5. release-please keeps a release PR open. Merging it tags `vX.Y.Z`, which deploys to production after a required approval.

## Local checks

```bash
cd platform && npm ci && (cd web && npm ci)
npm run check            # typecheck + lint + tests
npm run db:migrate:local && npx wrangler dev
```

## Database migrations

Add a new numbered file in `platform/migrations/`; never edit one that has shipped. Migrations must be additive (add tables or columns with defaults) so the previous Worker version keeps working while a deploy rolls out.
