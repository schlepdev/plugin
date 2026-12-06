# Schlep team skills and agents

Role skills and subagents shared by schlepdev/platform, plugin and web, so any Claude Code session works like the specialist it needs.

| Role | Skill (`/name mode`) | Agent | Modes |
| --- | --- | --- | --- |
| Product manager | `/pm` | `product-manager` | triage, review, spec, prioritise, release |
| Marketing | `/marketing` | `marketer` | draft, claims, launch, funnel |
| Design and UX/UI | `/design` | `designer` | steps, flow, ui, copy |
| Engineering | `/engineering` | `engineer` | build, review, ship, security |

The source of truth is this folder in schlepdev/platform. After editing, run `scripts/sync-team.sh` from platform to copy it into sibling checkouts of plugin and web, and open a PR in each.

Product management runs itself: a weekday triage and a weekly roadmap review run as scheduled Claude sessions using the `pm` skill. Conventions are in `docs/PRODUCT.md`.
