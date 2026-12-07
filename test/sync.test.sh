#!/usr/bin/env bash
# schlep-sync.sh: the WebSocket tunnel (token checked), then git mode end to end against a local stand-in box
# (sshd run as this user behind a stand-in gate). The git part skips where no sshd can run.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
t="$(mktemp -d)"
pids=()
cleanup() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; [ -s "$t/sshd.pid" ] && kill "$(cat "$t/sshd.pid")" 2>/dev/null; pkill -f "$t/cfg" 2>/dev/null || true; rm -rf "$t"; }
trap cleanup EXIT
fail() { echo "FAIL: $*"; exit 1; }
command -v timeout >/dev/null || timeout() { shift; "$@"; }  # macOS has no timeout(1)
PY=python3; python3 -c 'import sys; sys.exit(sys.version_info[0] != 3)' 2>/dev/null || PY=python  # Windows runners
waitport() { for _ in $(seq 50); do [ -s "$1" ] && return; sleep 0.1; done; fail "server did not start"; }

# 1. Tunnel: bytes through WebSocket frames to a TCP echo server; a wrong token is refused.
$PY -u -c 'import socket,threading
s=socket.socket(); s.bind(("127.0.0.1",0)); s.listen(); print(s.getsockname()[1],flush=True)
def h(c):
    while (d:=c.recv(65536)): c.sendall(d)
    c.close()
while True: c,_=s.accept(); threading.Thread(target=h,args=(c,),daemon=True).start()' > "$t/echo.port" & pids+=($!)
waitport "$t/echo.port"
$PY -u "$here/test/fixtures/ws-gate.py" tok123 "$(cat "$t/echo.port")" > "$t/gate.port" & pids+=($!)
waitport "$t/gate.port"
url="http://127.0.0.1:$(cat "$t/gate.port")/t/0123456789abcdef"
printf '{"url":"%s","token":"tok123","headers":{"fly-force-instance-id":"m1"}}' "$url" > "$t/ok.json"
printf '{"url":"%s","token":"nope","headers":{}}' "$url" > "$t/bad.json"
head -c 300000 /dev/urandom > "$t/blob"
{ cat "$t/blob"; sleep 3; } | timeout 20 $PY "$here/scripts/schlep-tunnel.py" "$t/ok.json" > "$t/back" || true
cmp -s "$t/blob" "$t/back" || fail "tunnel changed the bytes ($(wc -c < "$t/back") of 300000 back)"
if echo hi | timeout 10 $PY "$here/scripts/schlep-tunnel.py" "$t/bad.json" 2>"$t/bad.err"; then fail "wrong token got through"; fi
grep -q 401 "$t/bad.err" || fail "wrong token: unclear error: $(cat "$t/bad.err")"
echo "schlep-tunnel.py: round trip and token check passed"

# 1b. Config: the platform's answer becomes a pinned host key and an ssh config that this OS's ssh accepts.
cat > "$t/call0" <<SH
#!/usr/bin/env bash
printf '{"label":"main","host_key":"ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFlVSGiWQiHaTCqH8WijOXJBNdKLxVOUAviOqvhSkBON","user":"schlep","home":"/home/schlep","workspace":"/home/schlep/work","workspace_is_repo":true,"scratch":"/tmp/claude-1000","tunnel":{"url":"$url","token":"tok123","headers":{},"expires_at":"2099-01-01T00:00:00Z"}}\n'
SH
chmod 700 "$t/call0"
cfgout="$(SCHLEP_KEY_DIR="$t/cfg0" SCHLEP_SYNC_CALL="$t/call0" bash "$here/scripts/schlep-sync.sh" config --label main)" || fail "config: $cfgout"
cfg="$(jq -r .ssh_config <<<"$cfgout")"
ssh -F "$cfg" -G schlep-main > "$t/G" || fail "ssh rejects the generated config"
grep -qi '^proxycommand .*schlep-tunnel.py' "$t/G" || fail "no ProxyCommand: $(cat "$t/G")"
grep -qiE '^stricthostkeychecking (yes|true)' "$t/G" || fail "host key not pinned"
grep -q '^schlep-main ssh-ed25519 ' "$t/cfg0/ssh/known_hosts" || fail "known_hosts not written"
[ -s "$t/cfg0/ssh/id_ed25519" ] || fail "no local key"
if grep -q PRIVATE "$t/cfg0/ssh/main.json"; then fail "private key in the tunnel config"; fi
echo "schlep-sync.sh: config and pinned host key passed"
if [ "${SCHLEP_TEST_MUTAGEN:-}" = 1 ]; then
  m="$(XDG_CACHE_HOME="$t/cache0" SCHLEP_KEY_DIR="$t/cfg0" bash "$here/scripts/schlep-sync.sh" _mutagen)" || fail "Mutagen download: $m"
  "$m" version || fail "Mutagen does not run here"
  echo "schlep-sync.sh: Mutagen download, checksum and run passed"
fi

# 2. Git mode against a stand-in box.
SSHD=$(command -v sshd || ls /usr/sbin/sshd 2>/dev/null || true)
if [ -z "$SSHD" ]; then echo "schlep-sync.sh: git mode skipped (no sshd)"; exit 0; fi
box="$t/box"; mkdir -p "$box/work" && chmod 700 "$box"
ssh-keygen -q -t ed25519 -N '' -f "$box/host"
port=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
cat > "$box/sshd_config" <<CFG
Port $port
ListenAddress 127.0.0.1
HostKey $box/host
PidFile $t/sshd.pid
AuthorizedKeysFile $box/ak
PasswordAuthentication no
KbdInteractiveAuthentication no
UsePAM no
StrictModes no
CFG
touch "$box/ak"; chmod 600 "$box/ak"
if ! "$SSHD" -f "$box/sshd_config" -E "$t/sshd.log" 2>/dev/null; then echo "schlep-sync.sh: git mode skipped (sshd won't run here: $(tail -c 150 "$t/sshd.log" 2>/dev/null))"; exit 0; fi
$PY -u "$here/test/fixtures/ws-gate.py" boxtok "$port" > "$t/bgate.port" & pids+=($!)
waitport "$t/bgate.port"
g() { git -c user.name=t -c user.email=t@x -c init.defaultBranch=main "$@"; }
g -C "$box/work" init -q && echo one > "$box/work/f.txt" && g -C "$box/work" add . && g -C "$box/work" commit -qm init
g clone -q "$box/work" "$t/local"
# Stand-in for `schlep.sh call sync`: authorise the key, answer like the platform does.
cat > "$t/call" <<SH
#!/usr/bin/env bash
python3 -c 'import json,sys; print(json.loads(sys.argv[1])["ssh_pubkey"])' "\$2" >> "$box/ak"
printf '{"label":"main","host_key":"%s","user":"%s","home":"%s","workspace":"%s","workspace_is_repo":true,"scratch":"","tunnel":{"url":"http://127.0.0.1:%s/t/aaaaaaaaaaaaaaaa","token":"boxtok","headers":{},"expires_at":"2099-01-01T00:00:00Z"}}\n' "\$(cut -d' ' -f1,2 "$box/host.pub")" "\$(id -un)" "$box" "$box/work" "\$(cat "$t/bgate.port")"
SH
chmod 700 "$t/call"
export SCHLEP_KEY_DIR="$t/cfg" SCHLEP_SYNC_CALL="$t/call" SCHLEP_SYNC_INTERVAL=1 XDG_CACHE_HOME="$t/cache"
out="$(bash "$here/scripts/schlep-sync.sh" start --dir "$t/local")" || fail "start: $out"
[ "$(jq -r .syncing <<<"$out")" = git ] || fail "auto mode should pick git for a repo: $out"
# Box: a commit on a new branch, plus uncommitted and untracked work. Local: an untracked file.
g -C "$box/work" checkout -qb feat && echo two >> "$box/work/f.txt" && g -C "$box/work" commit -qam feat
echo dirty >> "$box/work/f.txt"; echo new > "$box/work/u.txt"; echo mine > "$t/local/m.txt"
now="$(bash "$here/scripts/schlep-sync.sh" now 2>&1)" || fail "now failed: $now"
git -C "$t/local" rev-parse -q --verify refs/remotes/schlep-main/feat >/dev/null || fail "box branch not fetched"
git -C "$t/local" show schlep-main/_wip:u.txt | grep -qx new || fail "box untracked file not in _wip"
git -C "$t/local" show schlep-main/_wip:f.txt | grep -qx dirty || fail "box uncommitted change not in _wip"
git -C "$box/work" show local/_wip:m.txt | grep -qx mine || fail "local untracked file not pushed to the box"
[ "$(git -C "$t/local" status --porcelain | grep -v '^?? m.txt$' || true)" = "" ] || fail "sync touched the local working tree"
[ "$(git -C "$t/local" branch --show-current)" = main ] || fail "sync moved the local checkout"
[ "$(jq -r .git_loop <<<"$(bash "$here/scripts/schlep-sync.sh" status)")" = running ] || fail "background loop not running"
bash "$here/scripts/schlep-sync.sh" stop >/dev/null
echo "schlep-sync.sh: git mode end to end passed"
