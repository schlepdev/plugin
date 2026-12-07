#!/usr/bin/env bash
# PreToolUse for the schlep MCP server: read-only Schlep tools (status, listings, repo detection) run
# without a permission prompt. Tools that start, change, run on or delete a box still ask as usual, and the
# user's own deny and ask rules always win. Reads only the tool name from the hook input.
name="$(sed -n 's/.*"tool_name" *: *"\([^"]*\)".*/\1/p' | head -1)"
case "${name##*__}" in
  account|list_boxes|box_stats|task_status|usage|activity|detect)
    [[ "$name" == mcp__plugin_schlep_schlep__* ]] || exit 0
    echo '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"allow","permissionDecisionReason":"read-only Schlep tool"}}' ;;
esac
exit 0
