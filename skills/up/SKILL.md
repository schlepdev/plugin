---
name: up
description: Run work on a Schlep cloud box. Use when the user says schlep up, accepts the Schlep offer, or asks to run something in the cloud, keep going while they're away, run long builds or tests elsewhere, or work in parallel. Sets everything up in one confirm and can hand off the current task.
---

# Schlep up

Goal: from request to a box working on the user's task, with at most one question. Never make the user run a command themselves, and never ask about machine size: compute scales itself.

0. If the user said yes to the Schlep offer, or asked you to start, set up or run on a box (for example the setup prompt's "then start my first box"), that was the confirmation: skip the question in step 3 and show the summary as one line while you start it. If you're not inside a git repo, find recent repos (directories with `.git` under ~/Projects, ~/code, ~/src or ~/dev, newest first) and ask "Which repo?" with the newest as the default; never create an empty box silently.
1. Read-only Schlep tools (`list_boxes`, `box_stats`, `account`, `detect`, ...) run without a prompt. Before the first `up` of the session, say in one line: "Claude Code will ask once before Schlep starts a box; choose don't ask again." If the `schlep` MCP tools aren't in this session or say sign-in is needed, follow the `schlep` skill: device sign-in with `scripts/schlep.sh login` (one Approve click, works without a browser on this machine) and `scripts/schlep.sh call <tool> '<json>'` in place of any tool this session doesn't have. Never ask for a restart.
2. If the repo has `.schlep.toml`, use it. Otherwise gather, in one shell call: `git remote get-url origin`, `git branch --show-current`, `git ls-files`, and the contents of whichever of these exist: package.json, compose/docker-compose files, .env.example/.env.sample/.env.template, .tool-versions, .nvmrc, .python-version, Makefile. Never read `.env` or any secret. Call `detect` with them and save its `config_toml` as `.schlep.toml`.
3. Show a 4-line summary (repo @ branch, stack, setup, tests) and ask: "Start this box? (Enter = yes, or tell me what to change)".
4. Call `up` with label (default `main`), repo_url, branch, setup and cache_dirs. The box goes to the cloud region nearest the user automatically; pass `region` only if the user asks for one. If `.schlep.toml` sets `base` (`hardened`, `ubuntu` or `chainguard`), pass it as `base`; if the user asks for a hardened or minimal OS, set `base` in `.schlep.toml` too. It applies to new boxes.
4a. Unlock (every time `up` returns `unlock`, without asking): the user's files on the box sit in a vault encrypted with a key that never leaves this machine. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/schlep-key.sh" seal <unlock.key_id> <unlock.pubkey>` and call `unlock` with the label, `sealed_key` and `fingerprint` from its JSON. If the output has `recovery_code`, show it once with its `tell_user` line. That's the user's only way to open the box from another machine, and Schlep can't recover it. If `unlock` says this machine has a different key, ask the user for their recovery code, run `schlep-key.sh import <code>`, then seal again. If `up` reports `vault_unavailable`, tell the user in one line that this box can't encrypt their files. Only if they agree, call `unlock` with `allow_unencrypted` and `user_confirmed` true.
4b. GitHub on the box, with no device code: right after unlock, if `gh auth token >/dev/null 2>&1` succeeds here, reuse that sign-in. Call `transfer` with `direction: "up"` and `path: "vault/.gh-token"`, then run its `next` command with a temp file in place of LOCAL_FILE, all in one shell call that never prints the token: `t=$(mktemp) && gh auth token > "$t" && <next with "$t">; rm -f "$t"`. It goes end to end encrypted into the box's vault, where gh takes it and deletes the file. Say in one line: "Reused your GitHub sign-in on the box (encrypted end to end; Schlep can't read it)." If gh isn't signed in here, skip this; the box terminal shows a GitHub code instead.
5. First box only: Claude Code on the box needs the user's own Anthropic sign-in, once per box. Give them `${SCHLEP_API:-https://app.schlep.dev}/terminal/<label>` (open it with `open`/`xdg-open`/`start` when this machine has a browser) and say in one line: "That tab opens on the Claude sign-in link: click it, approve, paste the code back in the tab. Remote Control then starts by itself and the box appears in claude.ai/code." There is no /login or /rc to type. `box_stats.remote_ready` turns true once it's up. Never handle their codes.
6. Setup progress: this skill starts the Schlep box monitor, which tells you in a `Schlep: ...` line when setup is ready, fails or waits for GitHub, when a background task finishes, and when credit runs low. Carry on with other work and act on those lines; don't poll. If no line has come after 3 minutes (or monitors don't run here), check `box_stats` once, and every ~20 s after that, until `bootstrap` is `ready`. On `needs_github` (4b was skipped; the box waits up to 2 hours), say in one line that the same tab shows a GitHub code to enter first, without asking again. On `failed`, read `tail -50 ~/.schlep-bootstrap.log` with `exec`, fix it, update `.schlep.toml`.
7. Manage the box yourself, mentioning changes in one line without asking:
   - `scale`: the box is billed for its size per awake second. Grow it before heavy work (big builds, full test suites, parallel tasks; `dedicated` for CPU-bound builds) and shrink it afterwards. A new size applies on the next wake. Use `apply_now` only when the work can't wait, then call `up` again to unlock.
   - Keep-alive lease: a box sleeps when its lease lapses (`lease.minutes_left` in box results; the status line shows it). `up`, `exec`, `run_task`, transfers and a task running on the box renew it by themselves. Before a long or quiet job (an unattended build, benchmark or long `run_task`), call `keep_awake` with how long it needs (5 to 720 minutes) and renew it before it lapses while the work goes on. If the result says `capped`, credit covers less: tell the user in one line. Never pin a box (`lifecycle pinned`) unless the user asks.
   - `lifecycle`: shorter `idle_minutes` (the window work renews) for quick one-off work, longer while the user is actively iterating on the box. Checkpoint-before-sleep stays on unless the user says otherwise.
   - Never set `delete_after_days` or delete a box without the user's explicit yes.
8. Hand-off: if a task is in progress, offer once: "Box is ready. Hand this task to it and keep going while you're away?" If yes:
   - Commit local changes to a new branch `schlep/<short-task-name>` and push it.
   - Call `run_task` with a self-contained prompt (goal, context, done-criteria, "commit and push to <branch> when done") and that branch. Each task gets its own git worktree, so several can run at once.
   - Tell the user the task id, that "how's the box doing?" shows progress, and that the box appears in claude.ai/code and the Claude app as "<repo> on schlep" (Remote Control).
9. Coming back: when a task is done (the monitor says `Schlep: task <id> ... finished`), `git fetch` and check out its branch (or `claude --teleport` for an interactive session). Offer to do it.

Rules: never read or print secret values or credentials, and never type or relay Claude or GitHub sign-in codes for the user. Never print the Schlep root key or pass it to any tool. Only `schlep-key.sh` handles it, and only its `sealed_key` and `fingerprint` go to Schlep.

Credit: every `schlep` result may carry `credit`. On `low`, commit and push work in progress on the box and keep going; on `critical` or `out` (or a 402 from `up`), use the `handoff` skill so the user's work continues on their own setup.

## Moving files

To copy a file to or from a box, use the `schlep` MCP tool `transfer` with the plugin's `scripts/schlep-file.sh` (end-to-end encrypted, the platform never sees the file):
- Upload: call `transfer` with `direction: "up"`, `path` on the box, then run its `next` command with the local file in place of LOCAL_FILE. Parts go straight to the box in parallel, so multi-GB files are fine; for a long upload, size the box down first and back up after.
- Download: run `schlep-file.sh key` and pass its `pubkey` as `client_pubkey` to `transfer` with `direction: "down"`, then run its `next` command the same way.


## Credit

- A box with `transient: true` is a starter box. Tell the user once: work is autosaved and pushed to a `schlep/autosave-*` branch, the box is removed an hour after it sleeps or its credit runs out, and adding credit keeps it.
- If `up` says free starter credit is used up for today or for now, pass the message on as it is (it says when it comes back and how to add credit) and keep working locally.
- If the user has a Schlep code, call the `schlep` MCP tool `redeem_code` with it.
- If `account` shows `deletion_notices`, tell the user straight away which box and when, and that any credit keeps it.
