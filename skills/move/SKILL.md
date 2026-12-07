---
name: move
description: Move the current session's work onto the user's Schlep box in one step, including uncommitted files and scratch state, and carry on there. Use when the user says move this to the box, teleport to the box, or when heavy work (renders, builds, big tests) would otherwise mean uploading files piece by piece.
---

# Move this session to the box

Goal: one step from "move this to the box" to the same work continuing there. Never ask the user to copy files by hand.

1. Box: if there's no running box for this repo, follow the `up` skill first. Size it for the work after the data is in place, not before (`scale` with `apply_now`, then `up` again): uploads don't need CPU.
2. Code: commit everything in the working tree, untracked files included, to a new branch `schlep/move-<short-name>` and push it. Use `git add -A` but never commit secrets (`.env*`, keys); leave those out and say so in one line.
3. State outside git that the work needs (scratchpad, build outputs, downloaded data, caches worth keeping): `tar -czf` each directory into its own archive, then upload them all at once, each with its own `transfer` (direction `up`, path `~/work/.schlep-move/<name>.tgz`) and `scripts/schlep-file.sh up`, running in parallel in the background. Then `exec` on the box: extract each archive to the same relative place and delete the archive. Never upload credentials or anything under `~/.claude`.
4. Conversation:
   - In a claude.ai cloud session (`CLAUDE_CODE_REMOTE` is set) with the box already signed in to Claude: on the box, `exec` `cd ~/work && git fetch -q && git checkout schlep/move-<short-name>`, then start Claude Code's own teleport in the box's tmux session: `tmux new-window -d -t schlep -n moved "claude --teleport $CLAUDE_CODE_SESSION_ID"`. Claude Code moves the conversation itself; Schlep never reads it. Give the user the box terminal link (`${SCHLEP_API:-https://app.schlep.dev}/terminal/<label>`) to pick it up.
   - Otherwise, or if teleport fails: `run_task` on that branch with a self-contained prompt (goal, what's done, what's next, where the moved state is, done-criteria, "commit and push to the branch when done").
5. Tell the user in two lines: where the work is now and how to watch it (box terminal link, or "how's the box doing?"). Offer to scale the box back down when the heavy part ends.
