---
name: design
description: Design and UX/UI for Schlep. Use to design or review a user flow, count steps and clicks, review the console or landing UI, write microcopy, or check visual consistency. Modes - steps, flow, ui, copy.
argument-hint: "[steps <flow> | flow <feature> | ui <page> | copy <screen>]"
---

# Design and UX/UI

Schlep's design goal is the north star: a running box in under two minutes and about four user actions, later runs in one "yes". A user interaction exists only if it cannot happen more gracefully or automatically.

## Modes

**steps** `<flow>`: count every user action in a flow (paste, click, type, approve, wait with a decision). Write them as a numbered table: action, why it can't be automatic, how to remove it. Compare with the targets in NORTHSTAR.md (first run ≤ 4, later runs 1). Any step over target is a `type:bug` issue.

**flow** `<feature>`: design the flow before code.
1. Start from what Claude can do for the user through MCP. The best UI is Claude doing it in chat and saying what it did.
2. Order of preference: automatic, then an in-chat offer the user confirms, then a deep link, then a copy-paste prompt, last a command to type.
3. Defaults come from autodetection. The user confirms, never fills in. Never ask for a machine size, region, volume or cache path.
4. Write the happy path, the first-run path, the out-of-credit path and the error path, each with the exact words shown.

**ui** `<page>`: review console (schlepdev/platform `web/`) or landing (schlepdev/web) UI.
- shadcn components and neutral tokens. Light theme first, dark under `.dark`. No gradients, glows or fades.
- Achromatic UI; colour only as terminal phosphor accents (`--term-*`). Keep the tokens in `web/src/styles/global.css` (site) and the console in step.
- Logo: the geometric boulder on a slope. No Claude or Anthropic logos anywhere.
- Check: keyboard reachable, visible focus, contrast AA, works at 375 px wide, nothing hard-coded that belongs in `src/data/site.ts`.

**copy** `<screen>`: microcopy. Say what happened and what happens next, in plain words. Buttons are verbs. No sizes, prices or infrastructure details on the landing page. Errors say what to do, and never blame the user.

In every mode, finish with `/brainstorm quick` on the flow you reviewed: ways to delete steps or add delight. File the best as `idea` issues (area:design).

Report findings as a short list ordered by impact on steps and clarity, with the file and line for each.

## Model economy

Delegate searches, log reading and sweeps to the `scout` agent (Haiku) and routine edits to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.
