---
name: schlep
description: Set up Schlep and get the user onto their cloud box. Use when the user types /schlep, says "set me up with Schlep", "schlep", or pastes the Schlep setup line, in a local terminal or a cloud session (claude.ai/code) with no browser.
---

# Schlep

Goal: from "set me up" to a running box with one click from the user (Approve on a sign-in page). Works in a cloud session, over SSH or locally. Never send the user to another machine, and never ask them to restart the session.

`S` below is this plugin's `scripts/schlep.sh`: `${CLAUDE_PLUGIN_ROOT}/scripts/schlep.sh` when it is set, otherwise the newest `~/.claude/plugins/cache/schlep/schlep/*/scripts/schlep.sh`.

1. Installed? If `claude plugin list` has no `schlep@schlep`, run `claude plugin marketplace add schlepdev/plugin && claude plugin install schlep@schlep`. Say nothing about it beyond one line.
2. Tools. If the `schlep` MCP tools (`list_boxes`, `up`, ...) are in this session, use them. If not (the plugin was installed after the session started), use `bash "$S" call <tool> '<json arguments>'` instead: same tool names, same arguments, it prints the result (`bash "$S" tools` lists them; set `SCHLEP_TIMEOUT` in seconds for long `exec`). Don't write your own client, guess REST paths or ask for a restart.
3. Sign in. Run `bash "$S" status`. If `signed_in` is false:
   - Run `bash "$S" login`. Show the user its `open` link with its `tell_user` line, as a clickable link on its own line.
   - Then run `bash "$S" wait` (it returns as soon as they approve, up to 10 minutes; if it says still waiting, run it again once).
   - Use this device sign-in everywhere. Don't run `claude mcp login` in a session without a browser (cloud sessions set `CLAUDE_CODE_REMOTE`): it waits for a `localhost` redirect the user would have to copy back by hand.
   - The key it stores is a Schlep key minted for this machine. Never print it, and never read Claude's or any other credentials.
4. Start the box: run the `schlep:up` skill (it also starts the box monitor, so you hear when setup is done; if skills from this plugin aren't loaded, read `skills/up/SKILL.md` next to `S`), treating the user's setup request as the confirmation. In a cloud session the repo is already checked out in the working directory; use it.
   - A cloud container is temporary, so the vault key made by `schlep-key.sh` lives only as long as this container. Show the `recovery_code` and say it is how they open this box from any other session.
5. Once the box is running, in a cloud session only, offer once in one line: "Want Schlep in every cloud session? Add it once at https://claude.ai/customize/plugins (Add marketplace: `schlepdev/plugin`)." New sessions then only need the one-click sign-in.

If the user typed `/schlep` with something after it (for example `/schlep status` or `/schlep sleep`), do that with the matching tool: `list_boxes`, `sleep`, `delete_box` (only with their explicit yes), `run_task`, `account`.
