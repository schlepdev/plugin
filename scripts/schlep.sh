#!/usr/bin/env bash
# Schlep without a browser on this machine and without a session restart. Works in cloud sessions
# (claude.ai/code), over SSH and in containers, as well as locally.
#   schlep.sh login             device sign-in: prints {"open": <link>} for the user and returns
#   schlep.sh wait              waits for the user's Approve (up to 10 min), prints {"signed_in": true}
#   schlep.sh status            {"signed_in": true|false}
#   schlep.sh call <tool> [json]  call a schlep MCP tool (same names and arguments as the MCP tools)
#                               and print its result; SCHLEP_TIMEOUT (seconds, default 900) for long exec
#   schlep.sh tools             list every tool with its arguments
#   schlep.sh headers           MCP headersHelper: the Authorization header if signed in, else {}
#   schlep.sh logout            forget this machine's Schlep key
# The key is a Schlep API key minted for this machine by the device sign-in. It is stored mode 600
# and never printed. Nothing here reads Claude or any other credential. Needs bash and curl.
set -euo pipefail
umask 077
API="${SCHLEP_API:-https://app.schlep.dev}"
DIR="${SCHLEP_KEY_DIR:-$HOME/.config/schlep}"
FILE="$DIR/api-key"

key() { [ -n "${SCHLEP_TOKEN:-}" ] && { printf '%s' "$SCHLEP_TOKEN"; return; }; [ -s "$FILE" ] && tr -d ' \n' < "$FILE"; return 0; }
field() { sed -n "s/.*\"$1\" *: *\"\\([^\"]*\\)\".*/\\1/p" | head -1; }
die() { printf '{"error":"%s"}\n' "$1"; exit 1; }

login() {
  if [ "$(status)" = '{"signed_in":true}' ]; then echo '{"signed_in":true,"already":true}'; return; fi
  local start code link
  start="$(curl -fsS -X POST "$API/auth/device/start")" || die "could not reach $API"
  code="$(printf '%s' "$start" | field device_code)"
  link="$(printf '%s' "$start" | field verification_uri_complete)"
  if [ -z "$code" ] || [ -z "$link" ]; then die "unexpected answer from $API"; fi
  mkdir -p "$DIR" && chmod 700 "$DIR" && printf '%s' "$code" > "$DIR/pending" && chmod 600 "$DIR/pending"
  printf '{"open":"%s","tell_user":"Open this link and press Approve (Continue with GitHub first if asked).","next":"schlep.sh wait"}\n' "$link"
}

# Waits for the user's Approve on the link from login (up to 10 min), then stores the key.
wait_login() {
  local code status_json
  [ -s "$DIR/pending" ] || die "no sign-in in progress: run schlep.sh login"
  code="$(cat "$DIR/pending")"
  for _ in $(seq 1 300); do
    status_json="$(curl -fsS -X POST "$API/auth/device/poll" -H 'content-type: application/json' -d "{\"device_code\":\"$code\"}" 2>/dev/null || true)"
    case "$(printf '%s' "$status_json" | field status)" in
      approved)
        printf '%s' "$status_json" | field token > "$FILE" && chmod 600 "$FILE" && rm -f "$DIR/pending"
        echo '{"signed_in":true}'; return ;;
      expired) rm -f "$DIR/pending"; die "sign-in link expired: run schlep.sh login again" ;;
    esac
    sleep 2
  done
  die "still waiting for Approve: run schlep.sh wait again"
}

# With no key here, a cloud environment's network secret for the Schlep host may still sign requests in.
auth() { local k; k="$(key)"; [ -n "$k" ] && printf 'authorization: Bearer %s' "$k" || printf 'x-schlep-client: script'; }

status() {
  if curl -fsS -o /dev/null -H "$(auth)" "$API/v1/me" 2>/dev/null; then echo '{"signed_in":true}'; else echo '{"signed_in":false}'; fi
}

call() {
  local tool="${1:?usage: schlep.sh call <tool> [json args]}" args="${2:-}"
  [ -n "$args" ] || args='{}'
  [[ "$tool" =~ ^[a-z_]+$ ]] || die "bad tool name"
  local out
  out="$(printf '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"%s","arguments":%s}}' "$tool" "$args" |
    curl -sS --max-time "${SCHLEP_TIMEOUT:-900}" -A schlep.sh -X POST "$API/mcp" -H "$(auth)" -H 'content-type: application/json' \
      -H 'accept: application/json, text/event-stream' --data-binary @-)" || die "could not reach $API (set SCHLEP_TIMEOUT for long commands)"
  # Streamable HTTP may answer as SSE: keep the JSON payload either way.
  out="$(printf '%s\n' "$out" | sed -n 's/^data: //p; /^{/p' | tail -1)"
  # Print the tool's own result text, not the JSON-RPC envelope; without jq, the raw answer.
  if command -v jq >/dev/null; then
    printf '%s' "$out" | jq -r 'if .error then "error: " + .error.message elif .result.isError then "error: " + (.result.content[0].text // "") else ([.result.content[]?.text] | join("\n")) end' 2>/dev/null || printf '%s\n' "$out"
  else
    printf '%s\n' "$out"
  fi
}

headers() {
  local k; k="$(key)"
  if [ -n "$k" ]; then printf '{"Authorization":"Bearer %s"}\n' "$k"; else echo '{}'; fi
}

case "${1:-}" in
  login) login ;;
  wait) wait_login ;;
  status) status ;;
  call) shift; call "$@" ;;
  headers) headers ;;
  tools) curl -fsS -A schlep.sh "$API/v1"; echo ;;
  logout) rm -f "$FILE"; echo '{"signed_in":false}' ;;
  *) sed -n '2,14p' "$0"; exit 2 ;;
esac
