#!/usr/bin/env bash
# Behaviour of hooks/session-start.sh: valid hook JSON, one-time offer, silence outside git repos,
# safe JSON escaping, and it never touches credentials.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
hook="$here/hooks/session-start.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

repo="$t/repo"; mkdir -p "$repo"; git -C "$repo" init -q
run() { (cd "${2:-$repo}" && CLAUDE_PLUGIN_DATA="$1" HOME="$t/home" bash "$hook"); }

# First session in a repo: valid hook output that carries the one-time offer.
first="$(run "$t/data")"
echo "$first" | jq -e '.hookSpecificOutput.hookEventName == "SessionStart"' >/dev/null || fail "not a SessionStart hook output"
ctx="$(echo "$first" | jq -r '.hookSpecificOutput.additionalContext')"
grep -q "offer once" <<<"$ctx" || fail "first run should make the one-time offer"
grep -q "claude mcp login plugin:schlep:schlep" <<<"$ctx" || fail "should say how to sign in"
[ -f "$t/data/offered" ] || fail "offer not remembered"

# Second session: no repeat offer, still valid.
second="$(run "$t/data" | jq -r '.hookSpecificOutput.additionalContext')"
grep -q "offer once" <<<"$second" && fail "offer repeated"
grep -q "never twice per session" <<<"$second" || fail "second run should give the gentle rule"

# Tool names the hook mentions are plain identifiers (the platform's e2e checks they exist).
grep -oE 'schlep MCP tools: [^)]*' "$hook" | sed 's/.*: //' | tr ',' '\n' | sed 's/^ *//' | while read -r n; do
  [[ "$n" =~ ^[a-z]+(_[a-z]+)*$ ]] || fail "odd tool name '$n'"
done

# Outside a git repo it says nothing and exits 0.
mkdir -p "$t/plain"
out="$(cd "$t/plain" && GIT_CEILING_DIRECTORIES="$t" CLAUDE_PLUGIN_DATA="$t/data2" HOME="$t/home" bash "$hook")" || fail "non-zero outside a repo"
[ -z "$out" ] || fail "spoke outside a git repo"

# Falls back to ~/.config/schlep when the plugin data dir isn't set, and survives an unwritable one.
(cd "$repo" && env -u CLAUDE_PLUGIN_DATA HOME="$t/home" bash "$hook" | jq -e . >/dev/null) || fail "fallback data dir"
[ -f "$t/home/.config/schlep/offered" ] || fail "fallback offer not remembered"
mkdir -p "$t/ro" && chmod 500 "$t/ro"
if [ "$(id -u)" != 0 ]; then run "$t/ro/data" | jq -e . >/dev/null || fail "unwritable data dir broke the hook"; fi

# Never reads or writes credentials or .env, and needs nothing beyond bash, git, mkdir, touch, sed.
grep -nE '\.claude/|credentials|\.env|ANTHROPIC|curl|wget' "$hook" && fail "hook references credentials or the network"

# Fast: well under the 5 s hook timeout.
s=$(date +%s%N); run "$t/data" >/dev/null; ms=$(( ($(date +%s%N) - s) / 1000000 ))
[ "$ms" -lt 1000 ] || fail "hook took ${ms} ms"
echo "session-start: all checks passed"
