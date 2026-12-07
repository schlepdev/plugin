#!/usr/bin/env bash
# schlep-msg.sh against a stand-in /mcp and a stand-in machine gate: send delivers with the ticket's headers (one
# ticket reused), read returns answers once and keeps a log, and the monitor prints each answer as one line.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
m="$here/scripts/schlep-msg.sh"
s="$here/scripts/schlep.sh"
t="$(mktemp -d)"
fail() { echo "FAIL: $*"; [ -f "$t/out" ] && cat "$t/out"; exit 1; }
mkdir -p "$t/gate" "$t/k" "$t/data"
python3 -u "$here/test/fixtures/msg-gate.py" "$t/gate" > "$t/gport" & g=$!
for _ in $(seq 50); do [ -s "$t/gport" ] && break; sleep 0.1; done
box='{"label":"main","status":"running","vault":"unlocked","lease":{"pinned":false,"minutes_left":25}}'
printf '{"boxes":[%s],"credit":null,"bootstrap":{"main":"ready"},"tasks":{},"gate":"http://127.0.0.1:%s"}' "$box" "$(cat "$t/gport")" > "$t/state.json"
python3 -u "$here/test/fixtures/mcp-server.py" "$t/state.json" > "$t/port" & srv=$!
w=""
trap 'kill $srv $g $w 2>/dev/null; rm -rf "$t"' EXIT
for _ in $(seq 50); do [ -s "$t/port" ] && break; sleep 0.1; done
printf 'sch_test\n' > "$t/k/api-key"
SCHLEP_API="http://127.0.0.1:$(cat "$t/port")"
export SCHLEP_API SCHLEP_KEY_DIR="$t/k" CLAUDE_PLUGIN_DATA="$t/data" SCHLEP_MSG_FROM="planner"
unset SCHLEP_TOKEN

# Send: delivered, with a line for the user; multi-line text from stdin; a named session that isn't there.
r="$(bash "$m" send main "Please rebase on main.")"
[ "$(printf '%s' "$r" | jq -r '.delivered_to[0]')" = "Fix login" ] || fail "send: $r"
printf '%s' "$r" | jq -r .tell_user | grep -q "Sent to Fix login on main" || fail "tell_user: $r"
printf 'line one\nline "two"\n' | bash "$m" send main - > /dev/null
r="$(bash "$m" send main --to nobody "hi")"
printf '%s' "$r" | jq -r .tell_user | grep -q "Nobody on main can take it right now (no session named nobody here)" || fail "queued: $r"
[ "$(jq -s length "$t/gate/inbox.jsonl")" = 3 ] || fail "inbox count"
[ "$(jq -s -r '.[1].text' "$t/gate/inbox.jsonl")" = $'line one\nline "two"' ] || fail "stdin text: $(cat "$t/gate/inbox.jsonl")"
[ "$(jq -s -r '.[0].from' "$t/gate/inbox.jsonl")" = planner ] || fail "from"
[ "$(jq -s -r '.[2].to' "$t/gate/inbox.jsonl")" = nobody ] || fail "to"
[ "$(jq -r .opened "$t/state.json")" = 1 ] || fail "ticket should be reused, opened $(jq -r .opened "$t/state.json") times"
[ "$(stat -c %a "$t/k/msg" 2>/dev/null || stat -f %Lp "$t/k/msg")" = 700 ] || fail "mailbox dir mode"
grep -rq gate-tok "$t/out" 2>/dev/null && fail "printed the token"
bash "$m" send main "" >/dev/null 2>&1 && fail "empty message accepted"
bash "$m" send "../x" "hi" >/dev/null 2>&1 && fail "bad label accepted"

# Read: answers once, then from the log.
printf '%s\n' '{"seq":1,"at":1,"from":"Fix login","to":null,"text":"Rebased; tests pass."}' > "$t/gate/outbox.jsonl"
r="$(bash "$m" read main)"
[ "$(printf '%s' "$r" | jq -r '.messages[-1].text')" = "Rebased; tests pass." ] || fail "read: $r"
[ "$(cat "$t/k/msg/main.cursor")" = 1 ] || fail "cursor"
[ "$(bash "$m" read main | jq '.messages | length')" = 1 ] || fail "read should not repeat"

# Monitor: a new answer becomes one Schlep line; a long or multi-line one points at read.
export SCHLEP_WATCH_FAST=1 SCHLEP_WATCH_SLOW=1 SCHLEP_WATCH_IDLE_ROUNDS=3
bash "$s" watch > "$t/out" 2>&1 & w=$!
for _ in $(seq 50); do [ -s "$t/data/watch.pid" ] && break; sleep 0.1; done
sleep 1
printf '%s\n' '{"seq":2,"at":2,"from":"Fix login","to":"planner","text":"Done: branch fix-login pushed.\nPR next?"}' >> "$t/gate/outbox.jsonl"
for _ in $(seq 60); do grep -q "message from Fix login" "$t/out" && break; sleep 0.2; done
grep -qx 'Schlep: message from Fix login on main to planner: Done: branch fix-login pushed. PR next? (whole message: schlep-msg.sh read main)' "$t/out" || fail "monitor line"
[ "$(grep -c "message from" "$t/out")" = 1 ] || fail "monitor repeated or printed old answers"
kill $w 2>/dev/null || true; w=""

# Close: the monitor stops looking at that machine.
bash "$m" close main | grep -q closed || fail close
[ ! -e "$t/k/msg/main.open" ] || fail "still open"
echo "schlep-msg: all checks passed"
