#!/usr/bin/env bash
# hooks/allow-read-only.sh: read-only Schlep tools skip the permission prompt; everything else is left alone.
set -euo pipefail
h="$(cd "$(dirname "$0")/.." && pwd)/hooks/allow-read-only.sh"
fail() { echo "FAIL: $*"; exit 1; }
ask() { printf '{"session_id":"x","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":{}}' "$1" | bash "$h"; }
for n in account list_boxes box_stats task_status usage activity detect; do
  ask "mcp__plugin_schlep_schlep__$n" | jq -e '.hookSpecificOutput.permissionDecision == "allow"' >/dev/null || fail "$n should be allowed"
done
for n in up unlock exec scale lifecycle sleep delete_box run_task transfer redeem_code admin_credit checkpoint optimize; do
  [ -z "$(ask "mcp__plugin_schlep_schlep__$n")" ] || fail "$n must still ask"
done
[ -z "$(ask mcp__other__list_boxes)" ] || fail "another server's tool was allowed"
[ -z "$(ask Bash)" ] || fail "Bash was allowed"
echo "hooks: all checks passed"
