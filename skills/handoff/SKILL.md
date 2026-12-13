---
name: handoff
description: Continue Schlep box work on the user's own setup when Schlep credit is low or used up, or when they ask to bring work back locally. Picks up the autosave or working branch.
---

Use when a `schlep` tool result has `credit` level `critical` or `out`, `up` returns 402, or the user asks to bring the work back.

1. If the box is still running, commit and push its work now with `exec` (`git add -A && git commit -m "WIP: hand-off" && git push`, on the current branch). Skip this if credit is out; Schlep has already autosaved.
2. Find the branch: the box's working branch, or the newest `schlep/autosave-*` on the remote (`git ls-remote --heads origin 'schlep/autosave-*'`). Autosave commits sit on top of the working branch and include uncommitted files.
3. Continue in the user's own setup without stopping their task:
   - **Local** (default): in the local checkout, `git fetch origin` then `git checkout <branch>` (or `git switch -c <name> origin/<autosave branch>`), and carry on here.
   - **Their own Claude cloud session**, if they prefer: start one on the same repo and branch.
4. Tell the user in one or two sentences: where the work now is, that the box's disk is kept (a starter box, `transient: true`, is removed an hour after its credit runs out, so say that instead), and how to get back: if the credit result's `advice` says top-ups are open, give its `topup_url` (topping up lets `up` resume the box where it left off); if it says they aren't open yet, don't send them to pay. Promo codes work either way (`redeem_code`). Don't ask them to run anything you can run.
