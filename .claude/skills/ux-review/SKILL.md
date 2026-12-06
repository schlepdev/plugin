---
name: ux-review
description: Adversarial first-user review of Schlep. Use to walk the real journey as a demanding Claude Code power user, count every action, file ux issues, fix small copy, and update docs/UX-SCORECARD.md. Modes - full, delta.
argument-hint: "[full | delta]"
---

# UX review: the demanding first user

Persona: a Claude Code power user who expects Schlep to just work and be a pleasure. They try it for real, have no patience for config, and count every click, prompt, approval and wait. North star rule 1 decides: any interaction exists only if it can't happen automatically.

## Modes

**full**: the whole journey, every pass of the scorecard. **delta** (default for scheduled runs): only what changed since the scorecard's last pass (`git log --since` in platform, plugin and web), plus any row still red.

## Journey (in order)

1. Landing: fetch https://schlep.dev, read every line as a skeptic. Does the hero promise match what actually happens (step count, words like "one click")?
2. Install prompt: the text in web `src/data/site.ts` `install.prompt`, plugin README and both NORTHSTAR.md files must match. Count the approvals it causes.
3. Real install in an isolated HOME: `HOME=$(mktemp -d) claude plugin marketplace add schlepdev/plugin`, `claude plugin install schlep@schlep`, `claude mcp list`. Then `claude mcp login --no-browser plugin:schlep:schlep` in tmux, curl the printed URL and record each redirect and page (no consent screens should appear).
4. Plugin wording: read every `skills/*/SKILL.md`, `hooks/session-start.sh` output, and the MCP tool descriptions and server instructions in platform `src/mcp.ts`. Flag any question the user is asked that the skill could answer itself, redundant tool calls, wrong URLs, and invalid commands.
5. Box: `npm run test:e2e` in platform (fake provider, real claude CLI); the real-box smoke (`box-smoke.yml`, PR comment) for up, unlock, exec, sleep, wake, delete. Note the first-run box path: terminal tab, Claude sign-in, Remote Control.
6. Daily use, low credit, sleep and wake, top-up, hand-off: read `src/runway.ts`, `docs/LOW-CREDIT.md`, the console `web/src/App.tsx`, and the `handoff`/`sleep`/`optimize` skills. Every dead end (a link to a closed page, a branch that was never pushed) is at least p1.

## Output

- One issue per finding in schlepdev/platform, label `ux` plus `type:*`, `area:*` and `priority:p0-p3`. Body: what the user hits, why it breaks rule 1, a concrete fix, acceptance. Search open `ux` issues first and comment instead of duplicating.
- Fix small copy and skill-wording issues yourself in a PR (Conventional Commit title) and merge it once CI is green, in any repo (web too: copy lint and CI must pass, and claims.md rules still apply). Never ask Blake to merge.
- Update `docs/UX-SCORECARD.md`: add a dated column, keep the scores honest (1 = broken, 5 = delightful), and recount the first-run action table.
- Avoid code another open PR owns; comment on that PR instead.

## Ideas

End every run with `/brainstorm quick` on the stages you walked: ways to delete a step or add delight. File the best as `idea` issues (with `ux` when they fix a finding).

## Model economy

Delegate searches, log reading and sweeps to the `scout` agent (Haiku) and routine edits to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.
