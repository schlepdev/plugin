#!/usr/bin/env bash
# scripts/schlep.sh without the network: headers for the MCP headersHelper, key handling, input checks.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
s="$here/scripts/schlep.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
export SCHLEP_KEY_DIR="$t/k" SCHLEP_API="http://127.0.0.1:9"
unset SCHLEP_TOKEN

# Not signed in: the headersHelper sends nothing, so Claude Code falls back to its own OAuth.
[ "$(bash "$s" headers)" = '{}' ] || fail "headers without a key should be {}"
bash "$s" status | jq -e '.signed_in == false' >/dev/null || fail "status without a key"

# Signed in: Authorization header as valid JSON, from the 600 key file or SCHLEP_TOKEN.
mkdir -p "$t/k"; printf 'sch_test\n' > "$t/k/api-key"
bash "$s" headers | jq -e '.Authorization == "Bearer sch_test"' >/dev/null || fail "headers from key file"
SCHLEP_TOKEN=sch_env bash "$s" headers | jq -e '.Authorization == "Bearer sch_env"' >/dev/null || fail "headers from SCHLEP_TOKEN"

# Tool names are plain identifiers (no JSON or shell injection through the name).
bash "$s" call 'x"y' '{}' >/dev/null 2>&1 && fail "bad tool name accepted"
# wait without login is a clear error, and logout forgets the key.
(bash "$s" wait || true) | jq -e '.error | test("login")' >/dev/null || fail "wait without login"
bash "$s" logout >/dev/null; [ ! -e "$t/k/api-key" ] || fail "logout left the key"
# Never prints a key anywhere but the headers command.
printf 'sch_secret\n' > "$t/k/api-key"
for c in status login wait; do (bash "$s" "$c" 2>&1 || true) | grep -q sch_secret && fail "$c printed the key"; done
echo "schlep.sh: all checks passed"
