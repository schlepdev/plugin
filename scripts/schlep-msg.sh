#!/usr/bin/env bash
# Messages between this Claude session and the Claude sessions on a Schlep machine, when Claude Code's own
# SendMessage can't reach them (a cloud session, no Remote Control here, or a reply that never came).
#   schlep-msg.sh send <label> [--to <session>] <text>   deliver into a session on the machine (default: the one
#                                                         most recently at work); "-" reads the text from stdin
#   schlep-msg.sh read <label>                            replies from the machine not shown yet
#   schlep-msg.sh poll                                    monitor helper: new replies from every open mailbox
#   schlep-msg.sh close <label>                           stop watching that machine's mailbox
# The text goes from here to the machine's own HTTPS port with a 30-minute token from the `messages` tool; it never
# passes through Schlep's servers and lives in the machine's RAM. On the machine, Claude answers with
# `schlep-msg "<text>"`; the Schlep monitor prints each answer as a "Schlep: message from ..." line.
set -euo pipefail
umask 077
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="${SCHLEP_KEY_DIR:-$HOME/.config/schlep}"
BOX="$DIR/msg"
OPEN_HOURS="${SCHLEP_MSG_OPEN_HOURS:-12}"

die() { printf '{"error":"%s"}\n' "$1"; exit 1; }
need_jq() { command -v jq >/dev/null || die "needs jq"; }
ok_label() { [[ "$1" =~ ^[a-z0-9][a-z0-9-]{0,40}$ ]] || die "bad label: $1"; }

# A ticket for the machine's mailbox, reused until 2 minutes before it expires.
ticket() {
  local label="$1" f="$BOX/$1.ticket" exp out
  if [ -s "$f" ]; then
    exp="$(jq -r '.expires_at // empty' "$f" 2>/dev/null)"
    if [ -n "$exp" ] && [ "$(date -u -d "$exp" +%s 2>/dev/null || date -u -j -f '%Y-%m-%dT%H:%M:%S' "${exp%%.*}" +%s 2>/dev/null || echo 0)" -gt $(( $(date +%s) + 120 )) ]; then
      cat "$f"; return
    fi
  fi
  out="$(bash "$HERE/schlep.sh" call messages "{\"label\":\"$label\"}")" || { printf '%s\n' "$out" >&2; return 1; }
  printf '%s' "$out" | jq -e '.available == true and (.url | startswith("https://") or startswith("http://127.0.0.1"))' >/dev/null 2>&1 || { printf '%s\n' "$out" >&2; return 1; }
  mkdir -p "$BOX" && chmod 700 "$BOX"
  printf '%s' "$out" > "$f"
  cat "$f"
}

# curl with the ticket's headers (Authorization and Fly's instance pin), never echoed.
gate() {
  local t="$1"; shift
  local args=() k v
  while IFS=$'\t' read -r k v; do args+=(-H "$k: $v"); done < <(printf '%s' "$t" | jq -r '.headers | to_entries[] | "\(.key)\t\(.value)"')
  curl -sS --max-time 30 -A schlep-msg.sh "${args[@]}" "$@"
}

send() {
  need_jq
  local label="${1:-}"; shift || true
  ok_label "$label"
  local to=""
  if [ "${1:-}" = "--to" ]; then to="${2:-}"; shift 2 || die "usage: send <label> --to <session> <text>"; fi
  local text
  if [ "$#" -eq 0 ] || [ "$*" = "-" ]; then text="$(cat)"; else text="$*"; fi
  [ -n "${text//[[:space:]]/}" ] || die "empty message"
  local from="${SCHLEP_MSG_FROM:-parent session on $(hostname -s 2>/dev/null || hostname)}"
  local t res
  t="$(ticket "$label")" || die "could not open the mailbox on $label (is it awake? up wakes it)"
  res="$(jq -n --arg from "$from" --arg text "$text" --arg to "$to" '{from: $from, text: $text} + (if $to == "" then {} else {to: $to} end)' |
    gate "$t" -X POST -H 'content-type: application/json' --data-binary @- "$(printf '%s' "$t" | jq -r .url)")" || die "could not reach $label"
  touch "$BOX/$label.open"
  printf '%s' "$res" | jq -c --arg label "$label" '. + {label: $label} + (if (.delivered_to // []) | length > 0
    then {tell_user: "Sent to \(.delivered_to | join(", ")) on \($label). Its answer will arrive as a Schlep message here."}
    else {tell_user: "Nobody on \($label) can take it right now (\(.reason // "no session")). Start a schlep there with run_task, or pick one of: \((.sessions // []) | join(", "))."} end)'
}

# New replies from one machine, one JSON object per line ({label, seq, from, text}); kept in a local log and
# the cursor moves past them.
fresh() {
  local label="$1" t cur res last
  t="$(ticket "$label" 2>/dev/null)" || return 0
  cur="$(cat "$BOX/$label.cursor" 2>/dev/null || echo 0)"
  res="$(gate "$t" "$(printf '%s' "$t" | jq -r .url)?after=$cur" 2>/dev/null)" || return 0
  last="$(printf '%s' "$res" | jq -r '.last // empty' 2>/dev/null)" || return 0
  [ -n "$last" ] || return 0
  # The machine's outbox starts again after a restart: never skip its first messages.
  if [ "$last" -lt "$cur" ]; then echo 0 > "$BOX/$label.cursor"; return 0; fi
  printf '%s' "$res" | jq -c --arg label "$label" '.messages[] | {label: $label, seq, from: (.from // "a session"), to, text}' | tee -a "$BOX/$label.log"
  printf '%s' "$res" | jq -r '[.messages[].seq] | max // empty' > "$BOX/$label.cursor.new"
  if [ -s "$BOX/$label.cursor.new" ]; then mv "$BOX/$label.cursor.new" "$BOX/$label.cursor"; else rm -f "$BOX/$label.cursor.new"; fi
  # Keep the local log short.
  if [ "$(wc -l < "$BOX/$label.log")" -gt 400 ]; then tail -200 "$BOX/$label.log" > "$BOX/$label.log.new" && mv "$BOX/$label.log.new" "$BOX/$label.log"; fi
}

# The last messages from a machine, fetching any new ones first.
read_one() {
  need_jq
  ok_label "${1:-}"
  mkdir -p "$BOX" && chmod 700 "$BOX" && touch "$BOX/$1.open"
  fresh "$1" >/dev/null
  { cat "$BOX/$1.log" 2>/dev/null || true; } | tail -"${SCHLEP_MSG_LAST:-20}" | jq -s -c --arg label "$1" '{label: $label, messages: .}'
}

# Every mailbox opened in the last OPEN_HOURS hours (a send or read marks it). Prints one line per message.
poll() {
  command -v jq >/dev/null || return 0
  [ -d "$BOX" ] || return 0
  local f label
  for f in "$BOX"/*.open; do
    [ -e "$f" ] || continue
    label="$(basename "$f" .open)"
    if [ -z "$(find "$f" -mmin "-$((OPEN_HOURS * 60))" 2>/dev/null)" ]; then rm -f "$f" "$BOX/$label.ticket"; continue; fi
    [ -n "${SCHLEP_MSG_ONLY:-}" ] && [[ " $SCHLEP_MSG_ONLY " != *" $label "* ]] && continue
    fresh "$label"
  done
}

case "${1:-}" in
  send) shift; send "$@" ;;
  read) shift; read_one "$@" ;;
  poll) poll ;;
  close) ok_label "${2:-}"; rm -f "$BOX/$2.open" "$BOX/$2.ticket"; echo '{"closed":true}' ;;
  *) sed -n '2,11p' "$0"; exit 2 ;;
esac
