---
name: sync
description: Keep the user's local folder and their Schlep machine in step automatically (git branches and uncommitted work, or plain folders file by file), and mirror the machine's scratch files back here. Use after a schlep starts, when the user wants local and cloud copies to match, asks to see a schlep's outputs, renders or logs here, or wants SSH, rsync or VS Code on the machine.
---

# Schlep sync

Words: say "schlep" and "machine" to the user, never "box".

Sync runs by itself once started; the user never picks a mode. Start it without asking, in one line, right after a machine is ready (the `up` skill does this), and whenever the user wants their local copy and the machine to match.

1. Run `"${CLAUDE_PLUGIN_ROOT}/scripts/schlep-sync.sh" start --label <label>` from the folder being worked on. If this session has a scratchpad directory, add `--scratch <that directory>`: the machine's temp and scratch files (logs, renders, reports) then appear under `<scratchpad>/schlep-<label>/` as they are written, and you can Read them (images and PDFs too) without asking the machine.
2. It picks the mode and prints JSON with `syncing` and `tell_user`. Say `tell_user` in one line.
   - `git` (the folder is a git repo): every 20 s, the machine's branches appear here as `schlep-<label>/<branch>` and its uncommitted and untracked work as `schlep-<label>/_wip` (a commit on top of its HEAD; `.gitignore` applies). The machine sees this side's as `local/<branch>` and `local/_wip`. Nothing checked out is moved on either side. To bring the machine's work here: `git merge schlep-<label>/<branch>` or `git checkout schlep-<label>/_wip -- <paths>`. To push the machine's branch to GitHub from here: `git push origin schlep-<label>/<branch>:refs/heads/<branch>`. `schlep-sync.sh now` does a round at once (a checkpoint).
   - `files` (a plain folder, any other SCM, big media): Mutagen syncs both ways as files change, with delta transfer, into `~/work/<folder name>` on the machine. It skips node_modules, virtualenvs, build caches and whatever `.gitignore` and `.schlepignore` list. If the same file changed on both sides, it stops for that file only and the monitor says so (`Schlep: sync with box ... has files changed on both sides`). Ask the user which copy wins, then run `schlep-sync.sh keep local|box <path> --label <label>`.
   - `none` (home or root folder): only SSH and the scratch mirror.
   Pass `--mode git|files|none` only if the user asks for something else.
3. The Schlep monitor reports conflicts, failures and a stopped sync as `Schlep: sync ...` lines; act on them. `schlep-sync.sh status` reports health. `schlep-sync.sh stop` stops syncing (files stay on both sides). `schlep-sync.sh ssh [command]` runs a command on the machine over the same tunnel; `schlep-sync.sh config` gives the ssh config path for `rsync -e "ssh -F <path>"`, `scp -F` or VS Code Remote-SSH (host `schlep-<label>`).

Background tasks (`run_task`) are throwaway: their results come back as git branches plus the scratch mirror, so don't sync a task's worktree.

Security, if asked: the tunnel is SSH inside the machine's HTTPS port, with a key made on this machine (it never leaves it) and the machine's own host key pinned. Schlep and the hosting provider only carry ciphertext. Tokens last 24 h and renew by themselves. Never print or move the private key in `~/.config/schlep/ssh`.
