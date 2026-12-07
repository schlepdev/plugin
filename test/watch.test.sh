#!/usr/bin/env bash
# schlep.sh watch (the plugin monitor) against a stand-in /mcp: quiet first look, then one line per change
# (setup ready, task finished, credit low), a status line cache, one watcher per machine, and no key printed.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
s="$here/scripts/schlep.sh"
t="$(mktemp -d)"
fail() { echo "FAIL: $*"; [ -f "$t/out" ] && cat "$t/out"; cat "$t/k/status" "$t/data/watch.state" 2>/dev/null; exit 1; }
state() { printf '%s' "$1" > "$t/state.tmp" && mv "$t/state.tmp" "$t/state.json"; }
box='{"label":"main","status":"running","vault":"unlocked","lease":{"pinned":false,"minutes_left":25}}'
state "{\"boxes\":[$box],\"credit\":null,\"bootstrap\":{\"main\":\"running\"},\"tasks\":{\"main\":\"t1 running fix the tests\"}}"
python3 -u "$here/test/fixtures/mcp-server.py" "$t/state.json" > "$t/port" & srv=$!
trap 'kill $srv $w 2>/dev/null; rm -rf "$t"' EXIT
for _ in $(seq 50); do [ -s "$t/port" ] && break; sleep 0.1; done
mkdir -p "$t/k" "$t/data"; printf 'sch_test\n' > "$t/k/api-key"
SCHLEP_API="http://127.0.0.1:$(cat "$t/port")"
export SCHLEP_API SCHLEP_KEY_DIR="$t/k" CLAUDE_PLUGIN_DATA="$t/data"
export SCHLEP_WATCH_FAST=1 SCHLEP_WATCH_SLOW=1 SCHLEP_WATCH_IDLE_ROUNDS=3
unset SCHLEP_TOKEN
bash "$s" watch > "$t/out" 2>&1 & w=$!
waitfor() { for _ in $(seq 60); do grep -q "$1" "$t/out" && return 0; sleep 0.2; done; fail "no line matching: $1"; }
for _ in $(seq 50); do [ -s "$t/k/status" ] && break; sleep 0.1; done
[ -s "$t/out" ] && fail "first look should be silent"
grep -qx "main running 25m" "$t/k/status" || fail "status cache: $(cat "$t/k/status")"
# A second watcher on the same machine exits at once.
timeout 5 bash "$s" watch || fail "second watcher did not exit"
state "{\"boxes\":[$box],\"credit\":{\"level\":\"low\",\"minutes_left\":42,\"advice\":\"Commit and push work in progress.\"},\"bootstrap\":{\"main\":\"ready\"},\"tasks\":{\"main\":\"t1 0 fix the tests\"}}"
waitfor "box main finished setup and is ready"
waitfor "task t1 on box main finished (exit 0)"
waitfor "credit low (about 42 min left). Commit and push"
box='{"label":"main","status":"running","vault":"unlocked","lease":{"pinned":false,"minutes_left":8}}'
state "{\"boxes\":[$box],\"credit\":{\"level\":\"low\",\"minutes_left\":42,\"advice\":\"Commit and push work in progress.\"},\"bootstrap\":{\"main\":\"ready\"},\"tasks\":{\"main\":\"t1 0 fix the tests\"}}"
waitfor "box main sleeps in 10 minutes or less unless kept awake"
box='{"label":"main","status":"running","vault":"unlocked","lease":{"pinned":true,"minutes_left":null}}'
state "{\"boxes\":[$box],\"credit\":{\"level\":\"low\",\"minutes_left\":42,\"advice\":\"Commit and push work in progress.\"},\"bootstrap\":{\"main\":\"ready\"},\"tasks\":{\"main\":\"t1 0 fix the tests\"}}"
for _ in $(seq 30); do grep -q "pinned · credit low" "$t/k/status" && break; sleep 0.2; done
SCHLEP_KEY_DIR="$t/k" bash "$s" statusline | grep -qx "schlep: main running pinned · credit low" || fail "statusline: $(bash "$s" statusline)"
# Nothing changes: no repeats, and the watcher stops by itself after the idle rounds.
for _ in $(seq 50); do kill -0 $w 2>/dev/null || break; sleep 0.2; done
kill -0 $w 2>/dev/null && fail "watcher did not stop when idle"
[ "$(grep -c "finished setup" "$t/out")" = 1 ] || fail "repeated lines"
[ ! -e "$t/data/watch.pid" ] || fail "lock left behind"
grep -q sch_test "$t/out" && fail "printed the key"
# Sync health: a git sync whose loop died is reported once, then recovery is reported.
mkdir -p "$t/k/ssh"; printf 'git\n' > "$t/k/ssh/main.state.mode"
: > "$t/out"
bash "$s" watch > "$t/out" 2>&1 & w=$!
for _ in $(seq 50); do [ -s "$t/data/watch.pid" ] && break; sleep 0.1; done
seen() { for _ in $(seq 100); do grep -qx "$1" "$t/data/watch.state" 2>/dev/null && return 0; sleep 0.2; done; fail "watcher never saw: $1"; }
seen "sync main stopped"   # the first look is silent
printf 'files\n' > "$t/k/ssh/main.state.mode"
seen "sync main ok"
printf 'git\n' > "$t/k/ssh/main.state.mode"
waitfor "sync with box main stopped"
printf 'files\n' > "$t/k/ssh/main.state.mode"
waitfor "sync with box main is healthy again"
kill $w 2>/dev/null || true
echo "watch: all checks passed"
