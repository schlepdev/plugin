# Schlep team skills and agents

Role skills and subagents shared by schlepdev/platform, plugin and web, so any Claude Code session works like the specialist it needs.

| Role | Skill (`/name mode`) | Agent | Modes |
| --- | --- | --- | --- |
| Product manager | `/pm` | `product-manager` | triage, review, spec, prioritise, release |
| Marketing | `/marketing` | `marketer` | draft, claims, launch, funnel |
| Design and UX/UI | `/design` | `designer` | steps, flow, ui, copy |
| Engineering | `/engineering` | `engineer` | build, review, ship, security |
| UX review (demanding first user) | `/ux-review` | `ux-reviewer` | full, delta |
| Scout (cheap searches, logs, sweeps) | none | `scout` (Haiku) | read-only |
| Brainstorm (every loop) | `/brainstorm` | preloaded by product-manager, marketer, designer, ux-reviewer | quick, deep, with-person |

The source of truth is this folder in schlepdev/platform. After editing, run `scripts/sync-team.sh` from platform to copy it into sibling checkouts of plugin and web, and open a PR in each.

Product management runs itself: a weekday triage and a weekly roadmap review run as scheduled Claude sessions using the `pm` skill. Conventions are in `docs/PRODUCT.md`.

A daily UX review runs as a scheduled Claude session using the `ux-review` skill; its scores live in `docs/UX-SCORECARD.md`.

## Model economy (Blake, 2026-12-06)

Use the cheapest model that does the job well. Delegate rather than do routine work on the top model.

| Work | Model | How |
| --- | --- | --- |
| Searches, sweeps across repos, reading CI or deploy logs, issue/PR triage lists, web lookups, summaries | Haiku | `scout` agent |
| Routine coding, tests, docs, copy, drafts, claim checks, step counts, UX walks | Sonnet | `engineer`, `marketer`, `designer`, `product-manager`, `ux-reviewer` (all `model: sonnet`) |
| Architecture, security, money logic (billing, ledger, Stripe, credits), hard debugging, final review before merge | Top model (Opus) | the main session, or an agent call with `model: opus` |

Scheduled loops follow the same rule: the loop's own session plans and reviews; it hands searches and log reading to `scout` and routine edits to the role agents.

Every scheduled loop starts with the quota guard in schlepdev/platform `docs/PRODUCT.md`: it skips the run when Blake's Claude usage is over 50% (Blake, 2026-12-13).
