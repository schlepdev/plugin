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
# counter block + n (mod 2^128), on 32-bit limbs so plain bash arithmetic never overflows
ctr_add() {
  local h="$1" n="$2" out="" j limb sum
  for j in 24 16 8 0; do
    limb=$((16#${h:$j:8})); sum=$((limb + n)); n=$((sum >> 32))
    out="$(printf '%08x' $((sum & 0xffffffff)))$out"
  done
  printf '%s' "$out"
}
# PUT one file to the box gate with retries; 4xx fails at once. Needs hdr=(...) set by the caller.
put_part() {
  local code try
  for try in 1 2 3 4 5; do
    code=$(curl -sS -o "$tmp/resp" -w '%{http_code}' -X PUT "${hdr[@]}" -H 'content-type: application/octet-stream' -T "$1" "$2" || true)
    [ "$code" = 200 ] && return 0
    case "$code" in 4??) die "box refused the upload ($code): $(tr -d '"{}' < "$tmp/resp")";; esac
    sleep $((try * 2))
  done
  die "upload failed at byte $3"
}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT; umask 077

# One opaque argument from the platform's `transfer` result (base64url JSON), so the command needs no quoting:
#   schlep-file.sh get <ticket> LOCAL_FILE    (box to here)
#   schlep-file.sh put <ticket> LOCAL_FILE    (here to box)
if [ "${1:-}" = get ] || [ "${1:-}" = put ]; then
  t="${2:-}"; if [ -z "$t" ] || [ -z "${3:-}" ]; then die "usage: schlep-file.sh $1 <ticket> LOCAL_FILE"; fi
  t=$(printf '%s' "$t" | tr '_-' '/+'); while [ $(( ${#t} % 4 )) -ne 0 ]; do t="$t="; done
  if ! j=$(printf '%s' "$t" | openssl base64 -d -A 2>/dev/null) || ! jq -e .url >/dev/null 2>&1 <<<"$j"; then die "that transfer ticket is damaged; call transfer again"; fi
  args=("$(jq -r .url <<<"$j")")
  if [ "$1" = get ]; then args=(down "${args[@]}" "$(jq -r .sealed <<<"$j")" "$(jq -r .size <<<"$j")" "$3")
  else args=(up "${args[@]}" "$(jq -r .pubkey <<<"$j")" "$3"); fi
  direct=$(jq -c '.direct // empty' <<<"$j"); [ -n "$direct" ] && args+=("$direct")
  rm -rf "$tmp"; exec bash "$0" "${args[@]}"
fi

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
    # internal: encrypt part number $4 (size $5) of plaintext $3 with the keys in $6 and PUT it straight to
    # the box; $2 is the direct JSON. CTR mode lets any part be encrypted alone (counter = iv + offset/16),
    # so nothing but the parts in flight is ever written locally.
    d="$2"; i="$4"; part="$5"; kd="$6"; off=$((i * part))
    url=$(jq -r .url <<<"$d")$off
    hdr=(-H "Authorization: Bearer $(jq -r .token <<<"$d")")
    while IFS= read -r h; do [ -n "$h" ] && hdr+=(-H "$h"); done < <(jq -r '.headers // {} | to_entries[] | "\(.key): \(.value)"' <<<"$d")
    dd if="$3" bs="$part" skip="$i" count=1 2>/dev/null | openssl enc -aes-256-ctr -K "$(hex "$kd/k")" -iv "$(ctr_add "$(hex "$kd/iv")" $((off / 16)))" > "$tmp/part"
    put_part "$tmp/part" "$url" "$off"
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
    if [ -n "$direct" ]; then
      # Straight to the box, with no local copy: one streaming pass for the MAC (nothing written), then
      # SCHLEP_PARALLEL parts (default 8) encrypted and sent at their offsets, then the MAC as the last 32 bytes.
      size=$(size_of "$file")
      { cat "$tmp/iv"; openssl enc -aes-256-ctr -K "$(hex "$tmp/k")" -iv "$(hex "$tmp/iv")" -in "$file"; } | openssl dgst -sha256 -mac HMAC -macopt hexkey:"$(hex "$tmp/m")" -binary > "$tmp/mac"
      part=$(jq -r '.part_bytes // 16777216' <<<"$direct"); part=$(( part / 16 * 16 )); n=$(( (size + part - 1) / part ))
      if [ "$n" -gt 0 ]; then
        seq 0 $((n - 1)) | xargs -P "${SCHLEP_PARALLEL:-8}" -I{} bash "$0" _dput "$direct" "$file" {} "$part" "$tmp" > "$tmp/puts" || die "upload failed: $(grep -m1 error "$tmp/puts" || true)"
      fi
      hdr=(-H "Authorization: Bearer $(jq -r .token <<<"$direct")")
      while IFS= read -r h; do [ -n "$h" ] && hdr+=(-H "$h"); done < <(jq -r '.headers // {} | to_entries[] | "\(.key): \(.value)"' <<<"$direct")
      put_part "$tmp/mac" "$(jq -r .url <<<"$direct")$size" "$size"
    else
      openssl enc -aes-256-ctr -K "$(hex "$tmp/k")" -iv "$(hex "$tmp/iv")" -in "$file" -out "$tmp/body"
      cat "$tmp/iv" "$tmp/body" | openssl dgst -sha256 -mac HMAC -macopt hexkey:"$(hex "$tmp/m")" -binary > "$tmp/mac"
      cat "$tmp/body" "$tmp/mac" > "$tmp/ct"; rm -f "$tmp/body"
      total=$(size_of "$tmp/ct"); n=$(( (total + CHUNK - 1) / CHUNK )); [ "$n" -gt 0 ] || n=1
      # Chunks go up in parallel (SCHLEP_PARALLEL, default 4); the box writes each at its offset.
      seq 0 $((n - 1)) | xargs -P "${SCHLEP_PARALLEL:-4}" -I{} bash "$0" _put "$url" "$tmp/ct" {} > "$tmp/puts" || die "upload failed: $(grep -m1 error "$tmp/puts" || true)"
    fi
    cat "$tmp/k" "$tmp/m" "$tmp/iv" > "$tmp/keys"; oaep_encrypt "$tmp/pub.pem" "$tmp/keys" "$tmp/sealed"
    # The box checks the MAC and decrypts; for big files that runs in the background and we poll for it.
    printf '{"sealed":"%s"}' "$(openssl base64 -A < "$tmp/sealed")" > "$tmp/fin"
    res=""
    for try in 1 2 3; do
      res=$(curl -fsS -X POST -H 'content-type: application/json' --data-binary @"$tmp/fin" "$url/finish") && break
      sleep $((try * 3))
    done
    [ -n "$res" ] || die "could not finish the upload"
    for _ in $(seq 600); do
      [ "$(jq -r '.pending // false' <<<"$res" 2>/dev/null)" = true ] || break
      sleep 3; res=$(curl -fsS "$url/finish" || echo '{"pending":true}')
    done
    printf '%s\n' "$res"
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
