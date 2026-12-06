# Contributing

Read [NORTHSTAR.md](NORTHSTAR.md) first; it decides trade-offs.

1. Branch from `main` (`feat/...`, `fix/...`). Never push to `main` directly.
2. Open a pull request with a [Conventional Commits](https://www.conventionalcommits.org) title (`feat(skills): ...`, `fix(hooks): ...`). It becomes the squash commit and the changelog line.
3. CI must pass (manifests, shellcheck, hook output, skill front matter) and a code owner must approve.
4. Squash-merge. release-please keeps a release PR open; merging it tags `vX.Y.Z` and bumps `.claude-plugin/plugin.json`. Users get it through `claude plugin marketplace update`.

## Try it locally

```bash
claude plugin marketplace add ./ && claude plugin install schlep@schlep
SCHLEP_API=http://localhost:8787 claude     # against a local platform (see schlepdev/platform)
```
