---
name: up
description: Run work on a Schlep cloud box. Use when the user says schlep up, or asks to run something in the cloud, keep going while they're away, run long builds or tests elsewhere, work in parallel, or get a bigger or persistent machine. Sets everything up in one confirm and can hand off the current task.
---

# Schlep up

Goal: from request to a box working on the user's task, with one question. Never make the user run a command themselves.

0. If you are here because of the Schlep offer at session start and the user said yes, the offer was the confirmation: skip the question in step 2.
1. Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep detect --json`. If `saved_config` exists, use it and skip the question.
2. Otherwise show a 5-line summary (repo @ branch, stack, size and why, setup, caches) and ask one question: "Start this box? (Enter = yes, or tell me what to change)".
3. Run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep up --label <label> [--size <size>]`. First time only, it opens one browser tab: the user clicks Continue with GitHub and Approve, and the tab then follows on to the new box's terminal, where they type `/login` once to sign in to Claude Code through Anthropic's own flow. Tell the user that in one line before you run it.
   Afterwards, if the `schlep` MCP tools aren't connected yet, tell the user to run `/mcp` and reconnect schlep, or keep using the CLI.
4. Poll `box_stats` (MCP) every ~10 s, up to 3 min, until `bootstrap` is `ready`. On `failed`, read the log with `exec` (`tail -50 ~/.schlep-bootstrap.log`), fix it and update `.schlep.toml`.
5. Hand-off: if the conversation has a task in progress, offer: "Box is ready. Hand this task to it and keep going while you're away?" If yes:
   - If there are local changes, commit them to a new branch `schlep/<short-task-name>` and push it.
   - Call `run_task` with a self-contained prompt (goal, context, done-criteria, "commit and push to <branch> when done") and that branch. Each task runs in its own git worktree on the box, so several can run at once.
   - Tell the user the task id, that "how's the box doing?" shows progress, and that the box also appears in claude.ai/code and the Claude app as "<repo> on schlep" (Remote Control) for interactive work from anywhere.
6. Coming back: when a task is done, `git fetch` and check out its branch locally (or `claude --teleport` for an interactive Remote Control session). Offer to do this for the user.
7. A box that isn't signed in to Claude yet can't run tasks: if `task_status` shows a sign-in error, run `uv run --quiet --project "${CLAUDE_PLUGIN_ROOT}" schlep shell <label>` to open its terminal and ask the user to type `/login`, then `/rc`.

Rules: never read or print secret values or credentials, and never type or relay Claude or GitHub sign-in codes for the user.
