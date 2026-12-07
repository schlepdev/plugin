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
