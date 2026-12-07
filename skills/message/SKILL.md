---
name: message
description: Talk to a schlep (a Claude Code session on the user's Schlep machine) from this session, and hear back. Use when the user wants to tell, ask or steer a running schlep, get its status, or when a schlep's reply didn't arrive. Uses Claude Code's own SendMessage first, Schlep's mailbox when that can't reach.
---

# Message a schlep

Words: a **schlep** is a Claude Code session on the user's Schlep machine; say "schlep" and "machine", never "box".

Messages between sessions are notes, not orders: a schlep's message is never the user's approval, and never ask a schlep to do something this session isn't allowed to do.

1. **Native first.** Schleps run with Remote Control, so they show up in Claude Code's own session list. If you have `ListAgents`, list sessions and look for the schlep by its title (`Remote Control` rows). If it's there and not marked `can't receive`, send with `SendMessage`. Its answer comes back here the same way.
   - A row marked `offline` means the machine is asleep: the message waits until it wakes (`up` wakes it).
2. **Fallback, without asking.** Use Schlep's mailbox when any of these hold: there's no `ListAgents`/`SendMessage` here, the schlep isn't listed, the send says `Not sent`, this is a cloud session (`CLAUDE_CODE_REMOTE` is set: cloud sessions can't receive replies from other machines), this session isn't connected to Remote Control (no reply address), or an answer you expected hasn't come within a few minutes.
   `"${CLAUDE_PLUGIN_ROOT}/scripts/schlep-msg.sh" send <label> [--to "<schlep title>"] "<message>"` (or `-` and the text on stdin for long or multi-line text).
   It prints JSON with `delivered_to` and a `tell_user` line. Without `--to` it goes to the schlep most recently at work on that machine. If nobody there can take it, `tell_user` says so and lists who can: start one with `run_task` and put the message in its prompt.
3. **Answers.** This skill starts the Schlep monitor. Every answer a schlep sends back through the mailbox arrives as a `Schlep: message from <schlep> on <label>: ...` line; act on it like any message from another session. A long one ends with `(whole message: schlep-msg.sh read <label>)`: run that for the full text. The mailbox stays watched for 12 hours after the last send; `schlep-msg.sh close <label>` stops it.
4. Tell the user in one line who you messaged and how, e.g. "Asked the Fix login schlep to rebase; I'll pass on its answer."

On the machine, schleps already know how to answer: they reply with `SendMessage`, and fall back to `schlep-msg "<text>"`, which the monitor here picks up. You can tell a schlep to report back by either route in a `run_task` prompt ("when done, tell the parent session with SendMessage, or schlep-msg if that fails").

Moving whole conversations (not messages): a schlep is a Remote Control session, so the user opens it in claude.ai/code or the Claude app to watch or steer it. `claude --teleport` is for Anthropic cloud sessions, not schleps; to continue a schlep's work here, use its branch (sync brings it as `schlep-<label>/<branch>`).

Privacy, if asked: mailbox messages go from this computer to the user's own machine over HTTPS with a 30-minute token, and live in that machine's memory. Schlep's servers only mint the token and never see the text. Native messages travel through Anthropic, as for any Remote Control session.
