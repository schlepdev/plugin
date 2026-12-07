#!/usr/bin/env bash
# schlep-file.sh round trip over several chunks against a local stand-in server (catches SIGPIPE under pipefail).
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
t="$(mktemp -d)"; export SCHLEP_XFER_DIR="$t/keys"
fail() { echo "FAIL: $*"; exit 1; }
python3 -u "$here/test/fixtures/xfer-server.py" > "$t/port" & srv=$!
trap 'kill $srv 2>/dev/null; rm -rf "$t"' EXIT
for _ in $(seq 50); do [ -s "$t/port" ] && break; sleep 0.1; done
url="http://127.0.0.1:$(cat "$t/port")/x/tok"
head -c 4000000 /dev/urandom > "$t/in"   # eight 512 KB chunks, uploaded in parallel
pub="$(bash "$here/scripts/schlep-file.sh" key | jq -r .pubkey)"
up="$(bash "$here/scripts/schlep-file.sh" up "$url" "$pub" "$t/in")" || fail "upload failed"
bash "$here/scripts/schlep-file.sh" down "$url" "$(jq -r .sealed <<<"$up")" "$(jq -r .size <<<"$up")" "$t/out" >/dev/null || fail "download failed"
cmp -s "$t/in" "$t/out" || fail "round trip changed the file"
echo "schlep-file.sh: multi-chunk round trip passed"

# Direct to the box: 1 MB parts (last one short), parallel, token and pin header from the direct JSON.
kill $srv; : > "$t/port"
python3 -u "$here/test/fixtures/xfer-server.py" > "$t/port" & srv=$!
for _ in $(seq 50); do [ -s "$t/port" ] && break; sleep 0.1; done
url="http://127.0.0.1:$(cat "$t/port")/x/tok"
base="http://127.0.0.1:$(cat "$t/port")"
direct="{\"url\":\"$base/d/\",\"token\":\"t0k\",\"headers\":{\"fly-force-instance-id\":\"m1\"},\"part_bytes\":1048576}"
head -c 3500000 /dev/urandom > "$t/in2"
pub="$(bash "$here/scripts/schlep-file.sh" key | jq -r .pubkey)"
up="$(bash "$here/scripts/schlep-file.sh" up "$url" "$pub" "$t/in2" "$direct")" || fail "direct upload failed"
bash "$here/scripts/schlep-file.sh" down "$url" "$(jq -r .sealed <<<"$up")" "$(jq -r .size <<<"$up")" "$t/out2" "$direct" >/dev/null || fail "direct download failed"
cmp -s "$t/in2" "$t/out2" || fail "direct round trip changed the file"
bad="${direct/t0k/nope}"
if SCHLEP_PARALLEL=1 timeout 60 bash "$here/scripts/schlep-file.sh" up "$url" "$pub" "$t/in2" "$bad" >/dev/null 2>&1; then fail "a bad token uploaded"; fi
echo "schlep-file.sh: direct round trip passed"

# One-argument tickets (base64url JSON from transfer), as the transfer `next` command uses them.
b64url() { openssl base64 -A | tr '/+' '_-' | tr -d '='; }
pub="$(bash "$here/scripts/schlep-file.sh" key | jq -r .pubkey)"  # each download uses a fresh key
tk=$(jq -cn --arg url "$url" --arg pubkey "$pub" --argjson direct "$direct" '{url:$url,pubkey:$pubkey,direct:$direct}' | b64url)
up="$(bash "$here/scripts/schlep-file.sh" put "$tk" "$t/in2")" || fail "ticket upload failed"
tk=$(jq -cn --arg url "$url" --arg sealed "$(jq -r .sealed <<<"$up")" --argjson size "$(jq -r .size <<<"$up")" --argjson direct "$direct" '{url:$url,sealed:$sealed,size:$size,direct:$direct}' | b64url)
rm -f "$t/out3"; bash "$here/scripts/schlep-file.sh" get "$tk" "$t/out3" >"$t/get.log" 2>&1 || fail "ticket download failed: $(tail -c 300 "$t/get.log")"
cmp -s "$t/in2" "$t/out3" || fail "ticket round trip changed the file"
bash "$here/scripts/schlep-file.sh" get "not-a-ticket" "$t/out4" >/dev/null 2>&1 && fail "a damaged ticket was accepted"
echo "schlep-file.sh: ticket round trip passed"

# The CTR counter for a part is iv + offset/16 over all 128 bits (OpenSSL and LibreSSL count that way).
eval "$(sed -n '/^ctr_add() {/,/^}/p' "$here/scripts/schlep-file.sh")"
[ "$(ctr_add ffffffffffffffffffffffffffffffff 1)" = 00000000000000000000000000000000 ] || fail "counter wrap"
[ "$(ctr_add 00000000ffffffffffffffff00000000 300000)" = 00000000ffffffffffffffff000493e0 ] || fail "counter add"
[ "$(ctr_add 0123456789abcdefffffffffffffffff 2)" = 0123456789abcdf00000000000000001 ] || fail "counter carry"
echo "schlep-file.sh: counter arithmetic passed"
