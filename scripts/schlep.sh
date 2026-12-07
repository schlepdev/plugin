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
#   schlep.sh watch             plugin monitor: prints one line when a box, its setup, a task or credit changes,
#                               and each message a session on a machine sends back (schlep-msg.sh)
#   schlep.sh statusline        one short line from the monitor's last look (no network), for /statusline
# The key is a Schlep API key minted for this machine by the device sign-in. It is stored mode 600
# and never printed. Nothing here reads Claude or any other credential. Needs bash and curl.
set -euo pipefail
umask 077
API="${SCHLEP_API:-https://app.schlep.dev}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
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

# One JSON-RPC tools/call to /mcp; prints the JSON-RPC answer (SSE or plain JSON).
rpc() {
  local tool="$1" args="${2:-}"
  [ -n "$args" ] || args='{}'
  [[ "$tool" =~ ^[a-z_]+$ ]] || die "bad tool name"
  local out
  out="$(printf '{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"%s","arguments":%s}}' "$tool" "$args" |
    curl -sS --max-time "${SCHLEP_TIMEOUT:-900}" -A schlep.sh -X POST "$API/mcp" -H "$(auth)" -H 'content-type: application/json' \
      -H 'accept: application/json, text/event-stream' --data-binary @-)" || die "could not reach $API (set SCHLEP_TIMEOUT for long commands)"
  # Streamable HTTP may answer as SSE: keep the JSON payload either way.
  printf '%s\n' "$out" | sed -n 's/^data: //p; /^{/p' | tail -1
}

call() {
  local tool="${1:?usage: schlep.sh call <tool> [json args]}" out
  out="$(rpc "$tool" "${2:-}")" || { printf '%s\n' "$out"; exit 1; }
  # Print the tool's own result text, not the JSON-RPC envelope; without jq, the raw answer.
  if command -v jq >/dev/null; then
    printf '%s' "$out" | jq -r 'if .error then "error: " + .error.message elif .result.isError then "error: " + (.result.content[0].text // "") else ([.result.content[]?.text] | join("\n")) end' 2>/dev/null || printf '%s\n' "$out"
  else
    printf '%s\n' "$out"
  fi
}

# Plugin monitor (monitors/monitors.json). Every line it prints reaches Claude as a notification, so it
# prints only changes: a box waking or sleeping, setup finishing or failing, a background task ending,
# credit running low. Polls fast only while something is happening and stops after about an hour of
# nothing, so an open session costs the platform almost nothing. One watcher per machine. Needs jq.
watch() {
  command -v jq >/dev/null || exit 0
  local data="${CLAUDE_PLUGIN_DATA:-$DIR}" quiet=0 unsigned=0 first=1 r busy boxes label status vault out awake
  mkdir -p "$data" "$DIR"
  local lock="$data/watch.pid" prev="$data/watch.state" cur="$data/watch.state.new"
  if [ -s "$lock" ] && kill -0 "$(cat "$lock")" 2>/dev/null; then exit 0; fi
  echo $$ > "$lock"
  # shellcheck disable=SC2064 # expand now: the locals are gone when the trap runs
  trap "rm -f $(printf '%q %q' "$lock" "$cur")" EXIT
  : > "$prev"
  SCHLEP_TIMEOUT=30
  while :; do
    busy=0
    r="$(rpc list_boxes '{}' 2>/dev/null)" || r=""
    if ! printf '%s' "$r" | jq -e '.result.structuredContent' >/dev/null 2>&1; then
      # Not signed in yet (or offline): wait for the device sign-in, give up after about 20 minutes.
      unsigned=$((unsigned + 1)); [ "$unsigned" -gt 40 ] && exit 0
      sleep "${SCHLEP_WATCH_WAIT:-30}"; continue
    fi
    unsigned=0
    : > "$cur"
    printf '%s' "$r" | jq -r '.result.structuredContent.credit | select(.) | "credit \(.level) \(.minutes_left // "-") \(.advice // "")"' >> "$cur"
    boxes="$(printf '%s' "$r" | jq -r '.result.structuredContent.items[]? | "\(.label) \(.status) \(.vault // "none") \(if .lease.pinned then "pinned" else (.lease.minutes_left // "-") end)"')"
    awake=""
    while read -r label status vault lease; do
      [ -n "$label" ] || continue
      echo "box $label $status $vault" >> "$cur"
      case "$status" in running) awake="$awake $label" ;; sleeping|stopped) continue ;; *) busy=1; continue ;; esac
      # Keep-alive lease: the status line shows it; one heads-up when 10 minutes or less are left.
      echo "lease $label ${lease:--}" >> "$cur"
      case "$lease" in ''|-|pinned) ;; *) [ "$lease" -le 10 ] 2>/dev/null && echo "sleepsoon $label" >> "$cur" && busy=1 ;; esac
      [ "$vault" = locked ] && continue
      # Setup progress, until it is ready.
      if grep -qx "setup $label ready" "$prev"; then
        echo "setup $label ready" >> "$cur"
      else
        out="$(rpc box_stats "{\"label\":\"$label\"}" 2>/dev/null | jq -r '.result.structuredContent.bootstrap // empty' 2>/dev/null)" || out=""
        [ -n "$out" ] && echo "setup $label $out" >> "$cur"
        [ "$out" = ready ] || busy=1
      fi
      # Background tasks: task_status lists "<id> <running|exit code> <prompt...>" per line.
      rpc task_status "{\"label\":\"$label\"}" 2>/dev/null | jq -r '.result.structuredContent.output // empty' 2>/dev/null |
        while read -r id st _; do [ -n "$id" ] && echo "task $label $id $st"; done >> "$cur" || true
      grep -q "^task $label [^ ]* running$" "$cur" && busy=1
    done <<< "$boxes"
    # Mailboxes (schlep-msg.sh): answers from sessions on a machine, printed as they come. While a mailbox is
    # open (a message went out in the last 12 hours), keep watching and look every 20 s.
    if [ -n "$awake" ] && compgen -G "$DIR/msg/*.open" >/dev/null; then
      quiet=0; busy=1
      SCHLEP_MSG_ONLY="$awake" bash "$HERE/schlep-msg.sh" poll 2>/dev/null | jq -r --argjson max "${SCHLEP_MSG_LINE:-600}" '
        (.text | gsub("[\r\n\t]+"; " ")) as $t
        | "Schlep: message from \(.from) on \(.label)\(if .to then " to \(.to)" else "" end): \($t[0:$max])"
          + (if ($t | length) > $max or (.text | test("\n")) then " (whole message: schlep-msg.sh read \(.label))" else "" end)' 2>/dev/null || true
    fi
    # Local sync (schlep-sync.sh): conflicts, failures, a stopped loop. While anything syncs, keep watching.
    if compgen -G "$DIR/ssh/*.state.mode" >/dev/null; then
      bash "$HERE/schlep-sync.sh" health 2>/dev/null >> "$cur" || true
      quiet=0
    fi
    if [ "$first" = 0 ]; then
      # New or changed lines only, as plain sentences for Claude.
      grep -vxFf "$prev" "$cur" | while read -r kind a b c; do
        case "$kind" in
          box) echo "Schlep: box $a is $b." ;;
          setup) case "$b" in
              ready) echo "Schlep: box $a finished setup and is ready." ;;
              failed) echo "Schlep: setup failed on box $a. Read tail -50 ~/.schlep-bootstrap.log with exec, fix it and update .schlep.toml." ;;
              needs_github) echo "Schlep: box $a is waiting for GitHub sign-in (private repo). Send the user to the box terminal for the one-time code." ;;
            esac ;;
          task) [ "$c" = running ] || echo "Schlep: task $b on box $a finished (exit $c). task_status with label $a and task $b shows its output." ;;
          credit) echo "Schlep: credit $a$([ "$b" = - ] || echo " (about $b min left)"). $c" ;;
          sync) case "$b" in
              conflict) echo "Schlep: sync with box $a has files changed on both sides: ${c#* }. Ask the user which copy wins, then run schlep-sync.sh keep local|box <path> --label $a." ;;
              error) echo "Schlep: sync with box $a is failing: $c. If the box is asleep it resumes after up; otherwise run schlep-sync.sh start --label $a again." ;;
              stopped) echo "Schlep: sync with box $a stopped. If work is still going, run schlep-sync.sh start --label $a again." ;;
              ok) if grep -q "^sync $a " "$prev"; then echo "Schlep: sync with box $a is healthy again."; fi ;;
            esac ;;
          sleepsoon) echo "Schlep: box $a sleeps in 10 minutes or less unless kept awake. If work on it is still going, call keep_awake with how long it needs; otherwise let it sleep." ;;
        esac
      done
    fi
    first=0
    mv "$cur" "$prev"
    # Status line cache, e.g. "main running 25m, scratch sleeping · credit low", where the statusline command reads it.
    awk '$1=="lease" && $3!="-"{l[$2]=($3=="pinned"?" pinned":" "$3"m")} $1=="box"{o[++n]=$2; s[$2]=$3} $1=="credit"{c=" · credit "$2}
      END{for(i=1;i<=n;i++) b=b (b?", ":"") o[i]" "s[o[i]] l[o[i]]; if(b c!="") print b c}' "$prev" > "$DIR/status"
    if [ "$busy" = 1 ]; then quiet=0; sleep "${SCHLEP_WATCH_FAST:-20}"
    else
      # Nothing happening for about an hour: stop. The up, ls or schlep skill starts the monitor again.
      quiet=$((quiet + 1)); [ "$quiet" -gt "${SCHLEP_WATCH_IDLE_ROUNDS:-30}" ] && exit 0
      sleep "${SCHLEP_WATCH_SLOW:-120}"
    fi
  done
}

statusline() {
  local f="$DIR/status"
  # Only a recent look (the monitor writes it); never a network call from the status line.
  [ -s "$f" ] && [ -n "$(find "$f" -mmin -15 2>/dev/null)" ] && printf 'schlep: %s\n' "$(cat "$f")"
  return 0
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
  watch) watch ;;
  statusline) statusline ;;
  *) sed -n '2,17p' "$0"; exit 2 ;;
esac
