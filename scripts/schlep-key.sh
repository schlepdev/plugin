#!/usr/bin/env bash
# Schlep user key: stays on this machine. Opens your box's encrypted vault; Schlep never sees it.
#   schlep-key.sh seal <key_id> <pubkey_b64>   seal the vault key for one box unlock (prints JSON)
#   schlep-key.sh fingerprint                  key fingerprint (safe to share; reveals nothing)
#   schlep-key.sh recovery                     print the recovery code (show only to the user)
#   schlep-key.sh import <recovery code>       use an existing key on a new machine
# Needs only bash and openssl (OpenSSL or LibreSSL). Key storage: macOS Keychain, else
# ~/.config/schlep/key (mode 600).
set -euo pipefail
umask 077
DIR="${SCHLEP_KEY_DIR:-$HOME/.config/schlep}"
FILE="$DIR/key"
SERVICE="dev.schlep.root-key"

have_keychain() { [ "$(uname -s)" = Darwin ] && command -v security >/dev/null && [ -z "${SCHLEP_KEY_DIR:-}" ]; }

load() {
  if have_keychain; then security find-generic-password -s "$SERVICE" -a "$USER" -w 2>/dev/null || true
  elif [ -f "$FILE" ]; then tr -d ' \n' < "$FILE"
  fi
}

store() {
  if have_keychain; then security add-generic-password -U -s "$SERVICE" -a "$USER" -w "$1" >/dev/null
  else mkdir -p "$DIR" && chmod 700 "$DIR" && printf '%s\n' "$1" > "$FILE" && chmod 600 "$FILE"
  fi
}

hmac() { printf '%s' "$2" | openssl dgst -sha256 -hmac "$1" | awk '{print $NF}'; }
fp() { hmac "$1" "schlep-fp-v1" | cut -c1-16; }
recovery_code() { printf '%s' "$1" | fold -w4 | paste -sd- -; }
valid() { [[ "$1" =~ ^[0-9a-f]{64}$ ]]; }
json_str() { printf '"%s"' "$(printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g')"; }

cmd="${1:-}"
case "$cmd" in
  seal)
    key_id="${2:?key_id}"; pub_b64="${3:?pubkey}"
    [[ "$key_id" =~ ^[A-Za-z0-9._-]{1,80}$ ]] || { echo '{"error":"bad key_id"}'; exit 1; }
    root="$(load)"; new=false
    if [ -z "$root" ]; then
      root="$(openssl rand -hex 32)"; store "$root"; new=true
    fi
    valid "$root" || { echo '{"error":"stored key is corrupt; import your recovery code"}'; exit 1; }
    tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
    printf '%s' "$pub_b64" | openssl base64 -d -A > "$tmp/pub.pem"
    grep -q "BEGIN PUBLIC KEY" "$tmp/pub.pem" || { echo '{"error":"bad public key"}'; exit 1; }
    hmac "$root" "schlep-vault-v1:$key_id" | tr -d '\n' > "$tmp/pass"
    if ! openssl pkeyutl -encrypt -pubin -inkey "$tmp/pub.pem" -pkeyopt rsa_padding_mode:oaep -in "$tmp/pass" -out "$tmp/sealed" 2>/dev/null; then
      openssl rsautl -encrypt -oaep -pubin -inkey "$tmp/pub.pem" -in "$tmp/pass" -out "$tmp/sealed"
    fi
    sealed="$(openssl base64 -A < "$tmp/sealed")"
    out="{\"sealed_key\":$(json_str "$sealed"),\"fingerprint\":\"$(fp "$root")\",\"new_key\":$new"
    if [ "$new" = true ]; then
      out="$out,\"recovery_code\":\"$(recovery_code "$root")\",\"tell_user\":\"Your Schlep key was created on this machine. Save this recovery code in your password manager: it is the only way to open your box from another machine, and Schlep cannot recover it.\""
    fi
    echo "$out}"
    ;;
  fingerprint)
    root="$(load)"; [ -n "$root" ] || { echo '{"fingerprint":null}'; exit 0; }
    echo "{\"fingerprint\":\"$(fp "$root")\"}"
    ;;
  recovery)
    root="$(load)"; [ -n "$root" ] || { echo "no key on this machine" >&2; exit 1; }
    recovery_code "$root"
    ;;
  import)
    shift; code="$(printf '%s' "$*" | tr -d ' \n-' | tr 'A-F' 'a-f')"
    valid "$code" || { echo '{"error":"recovery code should be 64 hex characters"}'; exit 1; }
    old="$(load)"
    if [ -n "$old" ] && [ "$old" != "$code" ]; then
      echo '{"error":"a different key already exists on this machine; refusing to overwrite it"}'; exit 1
    fi
    store "$code"
    echo "{\"imported\":true,\"fingerprint\":\"$(fp "$code")\"}"
    ;;
  *)
    sed -n '2,7p' "$0"; exit 1 ;;
esac
