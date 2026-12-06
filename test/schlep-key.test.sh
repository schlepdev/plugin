#!/usr/bin/env bash
# Round trip for scripts/schlep-key.sh against a box-side one-time key, as src/vault.ts does it.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
key="$here/scripts/schlep-key.sh"
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT
export SCHLEP_KEY_DIR="$t/client"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$t/box.pem" 2>/dev/null
pub="$(openssl pkey -in "$t/box.pem" -pubout | openssl base64 -A)"

out="$("$key" seal s-1-main-abc "$pub")"
echo "$out" | jq -e '.new_key == true and (.recovery_code | test("^([0-9a-f]{4}-){15}[0-9a-f]{4}$"))' >/dev/null
fp="$(echo "$out" | jq -r .fingerprint)"
[[ "$fp" =~ ^[0-9a-f]{16}$ ]]
[ "$(stat -c %a "$SCHLEP_KEY_DIR/key" 2>/dev/null || stat -f %Lp "$SCHLEP_KEY_DIR/key")" = 600 ]

# The box can open it, and it's the HMAC-derived per-box key, not the root key.
echo "$out" | jq -r .sealed_key | openssl base64 -d -A > "$t/sealed"
openssl pkeyutl -decrypt -inkey "$t/box.pem" -pkeyopt rsa_padding_mode:oaep -in "$t/sealed" -out "$t/pass"
root="$(tr -d '\n' < "$SCHLEP_KEY_DIR/key")"
[ "$(cat "$t/pass")" = "$(printf '%s' 'schlep-vault-v1:s-1-main-abc' | openssl dgst -sha256 -hmac "$root" | awk '{print $NF}')" ]
[ "$(cat "$t/pass")" != "$root" ]

# Second seal reuses the key and prints no recovery code.
"$key" seal s-1-main-abc "$pub" | jq -e '.new_key == false and (has("recovery_code") | not)' >/dev/null

# Import on a new machine gives the same fingerprint; overwriting a different key is refused.
code="$("$key" recovery)"
SCHLEP_KEY_DIR="$t/laptop2" "$key" import "$code" | jq -e --arg fp "$fp" '.fingerprint == $fp' >/dev/null
SCHLEP_KEY_DIR="$t/laptop3" "$key" seal x "$pub" >/dev/null
if SCHLEP_KEY_DIR="$t/laptop3" "$key" import "$code" >/dev/null; then echo "overwrote a key"; exit 1; fi

# Hostile inputs.
if "$key" seal "x; rm -rf /" "$pub" >/dev/null; then echo "accepted bad key_id"; exit 1; fi
if "$key" seal ok "bm90IGEga2V5" >/dev/null; then echo "accepted bad pubkey"; exit 1; fi
echo "schlep-key: all checks passed"
