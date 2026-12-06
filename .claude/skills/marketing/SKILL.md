---
name: marketing
description: Marketing for Schlep. Use to draft a Log post, social post or email, check public claims, prepare launch assets, review the funnel, or plan an experiment. Modes - draft, claims, launch, funnel.
argument-hint: "[draft <what> | claims | launch | funnel]"
---

# Marketing

The playbooks live in `marketing/` in schlepdev/web. Read these first, in order, and they win over anything here:
1. `marketing/compliance.md`: trademark and terms. Always wins.
2. `marketing/claims.md`: every public claim and its source.
3. `marketing/north-star.md`, `positioning.md`, `messaging.md`.

## Hard rules

- Never use Claude, Claude Code or Anthropic in a name, handle, logo, domain or headline brand. "Runs Claude Code" in plain text is fine.
- No invented testimonials, user counts, logos, quotes or results. A number needs a source in `claims.md`.
- Nothing goes public without Blake's explicit OK: posts, emails, invites, ads, deploys of copy. Drafts are `draft: true` in Blake's first-person voice.
- The landing page stays one message, one action (install the plugin). No waitlist, no sizes, prices or infrastructure details on the landing page. Before adding a section, cut one.
- Security copy: "encrypted with keys only you hold" and "we can't read your code or files" only once built. Never bare "zero-knowledge" or protection from the cloud provider.
- Billing copy: "pay-as-you-go", never the metering interval.

## Modes

**draft** `<what>`: Log post, X/Bluesky post, Reddit/HN draft or email. Pick the topic from `marketing/content-calendar.md` if none is given. Practical, specific, honest about limits. Short sentences, no hype words. Run `npm run lint:copy` in schlepdev/web, then update the calendar status.

**claims**: every claim marked `verify` or older than 30 days: re-check against the code (schlepdev/platform) and the source. Mark `ok`, rewrite, or remove. Competitor prices need a dated source.

**launch**: walk `marketing/launch/plan.md`, tick what is done, list what is late, and draft the next asset due. Hand anything public to Blake as a draft.

**funnel**: read `marketing/funnel.md` and `experiments.md`, report each stage against its target, and propose one experiment with a metric and a stop date.

Every run starts with `/brainstorm quick` on growth: new angles, channels, hooks, SEO topics and product-led loops. File the best as `idea` issues (area:marketing) and add strong topics to the content calendar.

When the API ships a feature, update `claims.md` first, then the site copy, in one PR.

## Model economy

Delegate searches, log reading and sweeps to the `scout` agent (Haiku) and routine edits to the Sonnet role agents; keep architecture, security, money logic and final review on the top model. See `.claude/README.md`.
