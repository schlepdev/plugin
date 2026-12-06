---
name: brainstorm
description: Creative ideation for Schlep. Use in every autonomous loop (triage, roadmap review, GTM, UX review) and whenever planning something new - generate many ideas, score them, file the best as `idea` issues and push the strongest into the roadmap. Modes - quick, deep, with-person.
argument-hint: "[quick <topic> | deep <topic> | with-person <topic>]"
---

# Brainstorm

Blake's standing rule (2026-12-06): every autonomous loop includes a creative step. Don't just maintain the backlog; invent what makes Schlep delightful, cheaper, faster or more talked about. Inspired by obra/superpowers' brainstorming skill (MIT), adapted for unattended runs.

## 1. Ground (2 minutes)

Read what bears on the topic: NORTHSTAR.md, the Roadmap issue (#47), open `idea` and `ux` issues (so you don't repeat them), recent merged PRs, and for GTM `marketing/positioning.md` and `funnel.md` in schlepdev/web.

## 2. Diverge: many ideas, no judging

`quick`: at least 5 ideas. `deep`: at least 15. Use at least three lenses per run, a different mix each time:

- **Delete a step.** Pick any user action in the journey and make it vanish.
- **Invert.** What if the box came to the user? What if Claude asked for nothing? What if it were free until it paid for itself?
- **The power user's day.** Overnight jobs, five parallel agents, a phone on a train, a 40 GB repo, a flaky test suite. What would make each moment magical?
- **Steal from elsewhere.** Vercel previews, Heroku buttons, Tailscale, OpenRouter, Raycast, game save-states. What transfers?
- **10x and 1/10th.** Ten times faster, or a tenth of the cost: what would have to be true?
- **The wow demo.** What would make someone post a clip of it unprompted?
- **Fear.** What would make a user leave, or never start? Turn each fear into a feature.
- **Distribution.** Ideas where the product spreads itself: share links, badges, templates, referral credit, directory listings.
- **Agent-native.** Things only possible because Claude drives the platform through MCP.

Wild ideas are welcome. Write each as one line: verb first, the user outcome.

## 3. Converge: score

Score each 1 to 5 on four axes. Add them up (max 20):

| Axis | 5 means |
| --- | --- |
| North star | Removes steps or cost; compliant; user-held keys intact |
| Impact | Many users notice, or it moves a milestone gate or the funnel |
| Confidence | We know users want it and that it works |
| Ease | A day or less, no new accounts or spend |

A compliance or security breach scores 0 whatever the rest.

## 4. Act

- **15+**: file as an issue in schlepdev/platform labelled `idea` plus `type:*`, `area:*` and `priority:p3`, with the score line (`Score 16 = N5 I4 C3 E4`), the lens it came from, and one paragraph of why. Search first; comment on an existing issue instead of duplicating.
- **18+, or an idea that clearly beats something already in a milestone**: also mark it `priority:p1` or `p2`, put it in the next milestone and say what it displaces (the pm skill decides in review mode).
- Everything else: list it in the run's summary, so nothing is lost.
- Caps: a `quick` run files at most 2 issues, a `deep` run at most 5.

## with-person

When Blake is in the conversation, ask one question at a time, offer 2 or 3 approaches with a recommendation, and let him choose before anything is filed.

## Never

File ideas that need spending, public posts or new accounts without `needs-blake`. Use Claude or Anthropic in any name. Promise features in public copy that aren't built.

## Model economy

Delegate searches, log reading and sweeps to the `scout` agent (Haiku) and routine edits to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.
