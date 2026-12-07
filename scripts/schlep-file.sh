#!/usr/bin/env bash
# End-to-end encrypted file transfer with a Schlep box. Bytes go from this machine straight to a
# short-lived transfer URL (the `transfer` MCP tool makes it); Schlep relays ciphertext only.
# Format: AES-256-CTR body, then HMAC-SHA256(mac key, iv || body); the 80 bytes of keys (enc, mac, iv)
# travel sealed with RSA-OAEP to the receiver's one-time public key.
# Needs bash, curl and openssl (and jq for direct transfers) (OpenSSL or LibreSSL). Works on macOS and Linux.
#
#   schlep-file.sh key                                   one-time keypair for a download; prints {"pubkey":...}
#   schlep-file.sh up   <url> <box_pubkey> <local file> [direct JSON]     encrypt and upload
#   schlep-file.sh down <url> <sealed> <size> <local file> [direct JSON]  download, verify, decrypt
# With the transfer's `direct` object (url, token, headers, part_bytes) parts go straight to the box over
# HTTPS, SCHLEP_PARALLEL at once (default 8); without it, 512 KB chunks go through Schlep (default 4).
set -euo pipefail
CHUNK=524288
KEYDIR="${SCHLEP_XFER_DIR:-${TMPDIR:-/tmp}/schlep-xfer-$(id -u)}"
die() { printf '{"ok":false,"error":"%s"}\n' "$1"; exit 1; }
hex() { od -An -tx1 "$1" | tr -d ' \n'; }
size_of() { wc -c < "$1" | tr -d ' '; }
oaep_encrypt() { openssl pkeyutl -encrypt -pubin -inkey "$1" -pkeyopt rsa_padding_mode:oaep -in "$2" -out "$3" 2>/dev/null || openssl rsautl -encrypt -oaep -pubin -inkey "$1" -in "$2" -out "$3"; }
oaep_decrypt() { openssl pkeyutl -decrypt -inkey "$1" -pkeyopt rsa_padding_mode:oaep -in "$2" -out "$3" 2>/dev/null || openssl rsautl -decrypt -oaep -inkey "$1" -in "$2" -out "$3"; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; umask 077

case "${1:-}" in
  _put)
    # internal: upload chunk number $4 of ciphertext file $3 to $2, with retries
    url="$2"; i="$4"; off=$((i * CHUNK))
    dd if="$3" bs="$CHUNK" skip="$i" count=1 2>/dev/null | openssl base64 -A > "$tmp/chunk"  # dd, not tail|head: SIGPIPE under pipefail
    for try in 1 2 3 4 5; do
      curl -fsS -X PUT --data-binary @"$tmp/chunk" -H 'content-type: text/plain' "$url?offset=$off" > /dev/null && exit 0
      sleep $((try * 2))
    done
    die "upload failed at byte $off"
    ;;
  _dput)
    # internal: PUT part number $4 (size $5) of ciphertext file $3 straight to the box; $2 is the direct JSON
    d="$2"; i="$4"; part="$5"; off=$((i * part))
    url=$(jq -r .url <<<"$d")$off
    hdr=(-H "Authorization: Bearer $(jq -r .token <<<"$d")")
    while IFS= read -r h; do [ -n "$h" ] && hdr+=(-H "$h"); done < <(jq -r '.headers // {} | to_entries[] | "\(.key): \(.value)"' <<<"$d")
    dd if="$3" bs="$part" skip="$i" count=1 2>/dev/null > "$tmp/part"
    for try in 1 2 3 4 5; do
      code=$(curl -sS -o "$tmp/resp" -w '%{http_code}' -X PUT "${hdr[@]}" -H 'content-type: application/octet-stream' -T "$tmp/part" "$url" || true)
      [ "$code" = 200 ] && exit 0
      case "$code" in 4??) die "box refused the upload ($code): $(tr -d '"{}' < "$tmp/resp")";; esac
      sleep $((try * 2))
    done
    die "upload failed at byte $off"
    ;;
  _dget)
    # internal: GET part number $4 (size $5) from the box into $3.<i>
    d="$2"; i="$4"; part="$5"; off=$((i * part))
    url="$(jq -r .url <<<"$d")$off?n=$part"
    hdr=(-H "Authorization: Bearer $(jq -r .token <<<"$d")")
    while IFS= read -r h; do [ -n "$h" ] && hdr+=(-H "$h"); done < <(jq -r '.headers // {} | to_entries[] | "\(.key): \(.value)"' <<<"$d")
    for try in 1 2 3 4 5; do
      code=$(curl -sS "${hdr[@]}" -o "$3.$i" -w '%{http_code}' "$url" || true)
      [ "$code" = 200 ] && exit 0
      case "$code" in 4??) die "box refused the download ($code)";; esac
      sleep $((try * 2))
    done
    die "download failed at byte $off"
    ;;
  key)
    mkdir -p "$KEYDIR"; chmod 700 "$KEYDIR"
    openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$KEYDIR/key.pem" 2>/dev/null || openssl genrsa -out "$KEYDIR/key.pem" 3072 2>/dev/null
    printf '{"pubkey":"%s"}\n' "$(openssl pkey -in "$KEYDIR/key.pem" -pubout 2>/dev/null | openssl base64 -A)"
    ;;
  up)
    url="$2"; pub="$3"; file="$4"; direct="${5:-}"
    [ -f "$file" ] || die "no such local file"
    printf '%s' "$pub" | openssl base64 -d -A > "$tmp/pub.pem"
    openssl rand 32 > "$tmp/k"; openssl rand 32 > "$tmp/m"; openssl rand 16 > "$tmp/iv"
    openssl enc -aes-256-ctr -K "$(hex "$tmp/k")" -iv "$(hex "$tmp/iv")" -in "$file" -out "$tmp/body"
    cat "$tmp/iv" "$tmp/body" | openssl dgst -sha256 -mac HMAC -macopt hexkey:"$(hex "$tmp/m")" -binary > "$tmp/mac"
    cat "$tmp/body" "$tmp/mac" > "$tmp/ct"; rm -f "$tmp/body"
    total=$(size_of "$tmp/ct")
    if [ -n "$direct" ]; then
      # Straight to the box: big parts in parallel, each written at its offset.
      part=$(jq -r '.part_bytes // 16777216' <<<"$direct"); n=$(( (total + part - 1) / part )); [ "$n" -gt 0 ] || n=1
      seq 0 $((n - 1)) | xargs -P "${SCHLEP_PARALLEL:-8}" -I{} bash "$0" _dput "$direct" "$tmp/ct" {} "$part" > "$tmp/puts" || die "upload failed: $(grep -m1 error "$tmp/puts" || true)"
    else
      n=$(( (total + CHUNK - 1) / CHUNK )); [ "$n" -gt 0 ] || n=1
      # Chunks go up in parallel (SCHLEP_PARALLEL, default 4); the box writes each at its offset.
      seq 0 $((n - 1)) | xargs -P "${SCHLEP_PARALLEL:-4}" -I{} bash "$0" _put "$url" "$tmp/ct" {} > "$tmp/puts" || die "upload failed: $(grep -m1 error "$tmp/puts" || true)"
    fi
    cat "$tmp/k" "$tmp/m" "$tmp/iv" > "$tmp/keys"; oaep_encrypt "$tmp/pub.pem" "$tmp/keys" "$tmp/sealed"
    printf '{"sealed":"%s"}' "$(openssl base64 -A < "$tmp/sealed")" | curl -fsS -X POST -H 'content-type: application/json' --data-binary @- "$url/finish"; echo
    ;;
  down)
    url="$2"; sealed="$3"; total="$4"; file="$5"; direct="${6:-}"
    [ -f "$KEYDIR/key.pem" ] || die "no download key: run schlep-file.sh key first"
    printf '%s' "$sealed" | openssl base64 -d -A > "$tmp/sealed"
    oaep_decrypt "$KEYDIR/key.pem" "$tmp/sealed" "$tmp/keys" || die "keys were sealed for a different key"
    head -c 32 "$tmp/keys" > "$tmp/k"; dd if="$tmp/keys" bs=1 skip=32 count=32 2>/dev/null > "$tmp/m"; tail -c 16 "$tmp/keys" > "$tmp/iv"
    : > "$tmp/ct"; off=0
    if [ -n "$direct" ]; then
      part=$(jq -r '.part_bytes // 16777216' <<<"$direct"); n=$(( (total + part - 1) / part ))
      seq 0 $((n - 1)) | xargs -P "${SCHLEP_PARALLEL:-8}" -I{} bash "$0" _dget "$direct" "$tmp/p" {} "$part" > "$tmp/gets" || die "download failed: $(grep -m1 error "$tmp/gets" || true)"
      for i in $(seq 0 $((n - 1))); do cat "$tmp/p.$i" >> "$tmp/ct"; rm -f "$tmp/p.$i"; done
      off=$total
    fi
    while [ "$off" -lt "$total" ]; do
      for try in 1 2 3; do
        curl -fsS "$url?offset=$off" > "$tmp/chunk" && break
        [ "$try" = 3 ] && die "download failed at byte $off"; sleep $((try * 2))
      done
      openssl base64 -d -A < "$tmp/chunk" >> "$tmp/ct"; off=$((off + CHUNK))
    done
    [ "$(size_of "$tmp/ct")" = "$total" ] || die "download incomplete"
    body=$((total - 32))
    tail -c 32 "$tmp/ct" > "$tmp/mac.want"
    { cat "$tmp/iv"; head -c "$body" "$tmp/ct"; } | openssl dgst -sha256 -mac HMAC -macopt hexkey:"$(hex "$tmp/m")" -binary > "$tmp/mac.got"
    cmp -s "$tmp/mac.want" "$tmp/mac.got" || die "integrity check failed"
    mkdir -p "$(dirname "$file")"
    head -c "$body" "$tmp/ct" | openssl enc -d -aes-256-ctr -K "$(hex "$tmp/k")" -iv "$(hex "$tmp/iv")" > "$file.schlep-part" && mv "$file.schlep-part" "$file"
    curl -fsS -X DELETE "$url" > /dev/null || true
    rm -f "$KEYDIR/key.pem"
    printf '{"ok":true,"size":%s,"path":"%s"}\n' "$(size_of "$file")" "$file"
    ;;
  *) echo "usage: schlep-file.sh key | up <url> <box_pubkey> <file> | down <url> <sealed> <size> <file>" >&2; exit 2 ;;
esac
