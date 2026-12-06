# Schlep team skills and agents

Role skills and subagents shared by schlepdev/platform, plugin and web, so any Claude Code session works like the specialist it needs.

| Role | Skill (`/name mode`) | Agent | Modes |
| --- | --- | --- | --- |
| Product manager | `/pm` | `product-manager` | triage, review, spec, prioritise, release |
| Marketing | `/marketing` | `marketer` | draft, claims, launch, funnel |
| Design and UX/UI | `/design` | `designer` | steps, flow, ui, copy |
| Engineering | `/engineering` | `engineer` | build, review, ship, security |
| UX review (demanding first user) | `/ux-review` | `ux-reviewer` | full, delta |
| Brainstorm (every loop) | `/brainstorm` | preloaded by product-manager, marketer, designer, ux-reviewer | quick, deep, with-person |

The source of truth is this folder in schlepdev/platform. After editing, run `scripts/sync-team.sh` from platform to copy it into sibling checkouts of plugin and web, and open a PR in each.

Product management runs itself: a weekday triage and a weekly roadmap review run as scheduled Claude sessions using the `pm` skill. Conventions are in `docs/PRODUCT.md`.

A daily UX review runs as a scheduled Claude session using the `ux-review` skill; its scores live in `docs/UX-SCORECARD.md`.
