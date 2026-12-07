#!/usr/bin/env bash
# Keep this machine's folder and a Schlep box in step, with proven tools over one SSH tunnel.
#   schlep-sync.sh start [--label L] [--dir D] [--mode auto|git|files|none] [--scratch DIR]
#       auto (default): a git repo syncs by git (branches both ways plus uncommitted and untracked work as
#       wip refs, every 20 s); any other folder syncs by Mutagen (two-way, delta transfer, on write);
#       none only opens SSH. With --scratch (the session's scratchpad), the box's temp and scratch files
#       mirror into DIR/schlep-<label>/ as they are written.
#   schlep-sync.sh status [--label L]     what is syncing and whether it is healthy (JSON)
#   schlep-sync.sh now [--label L]        one git round now (a checkpoint)
#   schlep-sync.sh stop [--label L]       stop syncing (files stay on both sides)
#   schlep-sync.sh keep local|box PATH [--label L]   settle a conflict: that side's copy wins
#   schlep-sync.sh health                 one line per active sync, for the monitor: ok, conflict, error, stopped
#   schlep-sync.sh ssh [--label L] [cmd]  a shell or command on the box (same tunnel)
#   schlep-sync.sh config [--label L]     path of the ssh config, for rsync -e, scp -F, VS Code Remote-SSH
# The tunnel is SSH inside a WebSocket to the box's HTTPS port, with this machine's own key (made here,
# never sent anywhere) and the box's host key pinned: Schlep and Fly's proxy only carry ciphertext.
# Needs bash, curl, ssh and python3 (stdlib). Mutagen is downloaded once, checksum-verified, for files mode.
set -euo pipefail
umask 077
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR="${SCHLEP_KEY_DIR:-$HOME/.config/schlep}"
SSHD="$DIR/ssh"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/schlep"
MUTAGEN_VERSION=0.18.1
INTERVAL="${SCHLEP_SYNC_INTERVAL:-20}"

die() { printf '{"error":"%s"}\n' "$1"; exit 1; }
# python3, or on Windows `python` (if it is 3) or the `py -3` launcher.
PY=""
for c in python3 python "py -3"; do
  if $c -c 'import sys; sys.exit(sys.version_info[0] != 3)' >/dev/null 2>&1; then PY="$c"; break; fi
done
[ -n "$PY" ] || die "sync needs python3 on this machine"
command -v ssh >/dev/null || die "sync needs an OpenSSH client (ssh) on this machine"
json() { $PY -c 'import json,sys; d=json.load(sys.stdin); v=d
for k in sys.argv[1].split("."): v=v.get(k) if isinstance(v,dict) else None
print("" if v is None else (json.dumps(v) if isinstance(v,(dict,list)) else str(v).lower() if isinstance(v,bool) else v))' "$1"; }

label=main dir="$PWD" mode=auto scratch=""
cmd="${1:-}"; [ $# -gt 0 ] && shift
pos=()
while [ $# -gt 0 ]; do
  case "$1" in
    --label) label="$2"; shift 2 ;;
    --dir) dir="$2"; shift 2 ;;
    --mode) mode="$2"; shift 2 ;;
    --scratch) scratch="$2"; shift 2 ;;
    --) shift; pos+=("$@"); break ;;
    *) if [ "$cmd" = ssh ]; then pos+=("$@"); break; fi; pos+=("$1"); shift ;;
  esac
done
set -- ${pos[@]+"${pos[@]}"}
[[ "$label" =~ ^[a-z0-9][a-z0-9-]{0,30}$ ]] || die "bad label"
HOST="schlep-$label"
CFG="$SSHD/config"
STATE="$SSHD/$label.state"
mkdir -p "$SSHD" "$CACHE" && chmod 700 "$DIR" "$SSHD"

# The wrapper every tool uses (git core.sshCommand, Mutagen's MUTAGEN_SSH_PATH): our config first, the
# user's own ~/.ssh/config after it for every other host.
# Only a directory we own (another user could have made it first on a shared machine).
CTL="/tmp/schlep-$(id -u)"
mkdir -p "$CTL" 2>/dev/null || true
if [ -d "$CTL" ] && [ -O "$CTL" ] && [ ! -L "$CTL" ]; then chmod 700 "$CTL"; else CTL=""; fi

wrappers() {
  mkdir -p "$SSHD/bin"
  printf '#!/bin/sh\nexec ssh -F "%s" "$@"\n' "$CFG" > "$SSHD/bin/ssh"
  printf '#!/bin/sh\nexec scp -F "%s" "$@"\n' "$CFG" > "$SSHD/bin/scp"
  chmod 700 "$SSHD/bin/ssh" "$SSHD/bin/scp"
}

write_config() {
  local f="$SSHD/config.new" l
  {
    for l in "$SSHD"/*.json; do
      [ -e "$l" ] || continue
      l="$(basename "$l" .json)"
      local user; user="$(json user < "$SSHD/$l.json")"
      printf 'Host schlep-%s\n  HostName schlep-%s\n  HostKeyAlias schlep-%s\n  User %s\n  IdentityFile "%s"\n  IdentitiesOnly yes\n  UserKnownHostsFile "%s"\n  StrictHostKeyChecking yes\n  ProxyCommand %s "%s" "%s"\n  ServerAliveInterval 20\n  ServerAliveCountMax 3\n' \
        "$l" "$l" "$l" "$user" "$SSHD/id_ed25519" "$SSHD/known_hosts" "$PY" "$HERE/schlep-tunnel.py" "$SSHD/$l.json"
      # Control sockets go under /tmp: macOS's long $HOME or $TMPDIR paths pass the 104-byte socket limit.
      case "$(uname -s)" in MINGW*|MSYS*|CYGWIN*) ;; *) [ -n "$CTL" ] && printf '  ControlMaster auto\n  ControlPath "%s/cm-%%C"\n  ControlPersist 120\n' "$CTL" ;; esac
    done
    printf 'Match all\n  Include ~/.ssh/config\n'
  } > "$f"
  mv "$f" "$CFG"
}

# Ask the platform for a tunnel (authorises this machine's public key on the box) and pin the host key.
open_tunnel() {
  [ -s "$SSHD/id_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -C "schlep-$(hostname 2>/dev/null | tr -cd 'a-zA-Z0-9-' | cut -c1-30)" -f "$SSHD/id_ed25519"
  local pub out err
  pub="$(cat "$SSHD/id_ed25519.pub")"
  out="$(${SCHLEP_SYNC_CALL:-"$HERE/schlep.sh" call} sync "$(printf '{"label":"%s","ssh_pubkey":"%s"}' "$label" "$pub")")" || true
  if ! printf '%s' "$out" | json tunnel.url >/dev/null 2>&1 || [ -z "$(printf '%s' "$out" | json tunnel.url 2>/dev/null)" ]; then
    err="$(printf '%s' "$out" | tr -d '"\n' | cut -c1-300)"
    die "could not open sync on box $label: $err"
  fi
  printf '%s' "$out" | $PY -c 'import json,sys; d=json.load(sys.stdin); t=d["tunnel"]
json.dump({"url":t["url"],"token":t["token"],"headers":t.get("headers") or {},"expires_at":t.get("expires_at"),"user":d["user"],"workspace":d.get("workspace"),"scratch":d.get("scratch"),"repo":d.get("workspace_is_repo")}, sys.stdout)' > "$SSHD/$label.json.new"
  mv "$SSHD/$label.json.new" "$SSHD/$label.json"
  touch "$SSHD/known_hosts"
  grep -v "^$HOST " "$SSHD/known_hosts" > "$SSHD/known_hosts.new" || true
  printf '%s %s\n' "$HOST" "$(printf '%s' "$out" | json host_key)" >> "$SSHD/known_hosts.new"
  mv "$SSHD/known_hosts.new" "$SSHD/known_hosts"
  wrappers
  write_config
  # Old control connections carry the old token's tunnel; start clean.
  ssh -F "$CFG" -O exit "$HOST" >/dev/null 2>&1 || true
}

box() { ssh -F "$CFG" -o BatchMode=yes -o ConnectTimeout=30 "$HOST" "$@"; }

# Fresh token when the old one is within 2 hours of expiry (tokens last 24 h).
refresh_if_due() {
  local exp
  exp="$(json expires_at < "$SSHD/$label.json" 2>/dev/null || true)"
  [ -n "$exp" ] && $PY -c 'import sys,datetime as d; e=d.datetime.fromisoformat(sys.argv[1].replace("Z","+00:00")); sys.exit(0 if (e-d.datetime.now(d.timezone.utc)).total_seconds()>7200 else 1)' "$exp" && return 0
  open_tunnel >/dev/null
}

# ---------- git mode: branches both ways, plus uncommitted and untracked work as wip refs ----------
# A wip ref is a commit of the whole working tree (what `git add -A` would take, so .gitignore holds),
# on top of HEAD, made with a throwaway index: the real index and working tree are never touched.
# shellcheck disable=SC2016 # runs later with its own arguments, here and on the box
WIP_SH='set -e; cd "$1"; g=$(git rev-parse --git-dir); t="$g/schlep-wip-index.$$"; trap "rm -f \"$t\"" EXIT
cp "$g/index" "$t" 2>/dev/null || true
GIT_INDEX_FILE="$t" git add -A >/dev/null 2>&1
tree=$(GIT_INDEX_FILE="$t" git write-tree); head=$(git rev-parse -q --verify HEAD || true)
old=$(git rev-parse -q --verify "$2^{tree}" 2>/dev/null || true); oldp=$(git rev-parse -q --verify "$2^" 2>/dev/null || true)
if [ "$tree" != "$old" ] || [ "$head" != "$oldp" ]; then
  c=$(GIT_AUTHOR_NAME=schlep GIT_AUTHOR_EMAIL=sync@schlep.dev GIT_COMMITTER_NAME=schlep GIT_COMMITTER_EMAIL=sync@schlep.dev git commit-tree "$tree" ${head:+-p "$head"} -m "schlep wip $(date -u +%FT%TZ)")
  git update-ref "$2" "$c"
fi'

# One round at a time (the background loop and `now` may overlap); a lock older than 5 minutes is stale.
git_round() {
  local i
  for i in $(seq 120); do
    mkdir "$STATE.lock" 2>/dev/null && break
    [ -n "$(find "$STATE.lock" -maxdepth 0 -mmin +5 2>/dev/null)" ] && rmdir "$STATE.lock" 2>/dev/null
    [ "$i" = 120 ] && { echo "another sync round is stuck"; return 1; }
    sleep 0.5
  done
  local rc=0
  git_round_locked || rc=$?
  rmdir "$STATE.lock" 2>/dev/null || true
  return "$rc"
}

git_round_locked() {
  local remote="$HOST" ws
  ws="$(json workspace < "$SSHD/$label.json")"
  # Box side: snapshot its working tree. Local side: the same.
  box "bash -s -- '$ws' refs/schlep/wip" <<< "$WIP_SH" >/dev/null
  bash -c "$WIP_SH" _ "$dir" refs/schlep/wip
  # Each side sees the other's branches as remote-tracking refs; nobody's checked-out branch is moved.
  git -C "$dir" fetch -q --prune "$remote" "+refs/heads/*:refs/remotes/$remote/*" "+refs/schlep/wip:refs/remotes/$remote/_wip" 2>&1 | tail -3
  git -C "$dir" push -q --force "$remote" "refs/heads/*:refs/remotes/local/*" "refs/schlep/wip:refs/remotes/local/_wip" 2>&1 | grep -v '^Everything up-to-date' | tail -3 || true
}

git_setup() {
  local ws remote="$HOST"
  [ "$(json repo < "$SSHD/$label.json")" = true ] || die "the box's workspace is not a git repo; use --mode files"
  ws="$(json workspace < "$SSHD/$label.json")"
  if git -C "$dir" remote get-url "$remote" >/dev/null 2>&1; then git -C "$dir" remote set-url "$remote" "$HOST:$ws"; else git -C "$dir" remote add "$remote" "$HOST:$ws"; fi
  # Only this remote's fetches and pushes use our ssh; core.sshCommand falls through to ~/.ssh/config otherwise.
  git -C "$dir" config core.sshCommand "\"$SSHD/bin/ssh\""
  git -C "$dir" config "remote.$remote.tagOpt" --no-tags
}

loop() {
  local fails=0
  echo $$ > "$STATE.pid"
  while :; do
    refresh_if_due || true
    if git_round > "$STATE.log" 2>&1; then fails=0; date -u +%FT%TZ > "$STATE.ok"
    else fails=$((fails + 1)); [ "$fails" -gt 180 ] && break; fi  # about an hour of the box asleep or gone
    sleep "$INTERVAL"
  done
  rm -f "$STATE.pid"
}

# ---------- files mode and scratch mirror: Mutagen ----------
mutagen_bin() {
  local os arch sum dest="$CACHE/mutagen-$MUTAGEN_VERSION"
  case "$(uname -s)" in Linux) os=linux ;; Darwin) os=darwin ;; MINGW*|MSYS*|CYGWIN*) os=windows ;; *) die "no Mutagen build for $(uname -s)" ;; esac
  case "$(uname -m)" in x86_64|amd64) arch=amd64 ;; arm64|aarch64) arch=arm64 ;; *) die "no Mutagen build for $(uname -m)" ;; esac
  local exe="$dest/mutagen"; [ "$os" = windows ] && exe="$dest/mutagen.exe"
  if [ ! -x "$exe" ]; then
    case "$os-$arch" in
      linux-amd64) sum=7735286c778cc438418209f24d03a64f3a0151c8065ef0fe079cfaf093af6f8f ;;
      linux-arm64) sum=bcba735aebf8cbc11da9b3742118a665599ac697fa06bc5751cac8dcd540db8a ;;
      darwin-amd64) sum=7d06f7d8fcfe90bc7e55cc834a2f2f20c2e0af9ea9bc35911fc4341ad56a9bbf ;;
      darwin-arm64) sum=6f810416d9e5fc4fd5e18431146f8b3c5a2056ba5a24f76c1e66da86eb3257e2 ;;
      windows-amd64) sum=3e237e77f69959ed520a0f877330a431507bb0a85d9da7919764ba0c87b702c7 ;;
      windows-arm64) sum=9ac53447e46f019be9d37f49c00eeed8635966b885ed29ef06b3ff19afdee532 ;;
    esac
    mkdir -p "$dest"
    local tgz="$dest/m.tgz"
    curl -fsSL -o "$tgz" "https://github.com/mutagen-io/mutagen/releases/download/v$MUTAGEN_VERSION/mutagen_${os}_${arch}_v$MUTAGEN_VERSION.tar.gz" || die "could not download Mutagen"
    local got; got="$( (sha256sum "$tgz" 2>/dev/null || shasum -a 256 "$tgz") | cut -d' ' -f1)"
    [ "$got" = "$sum" ] || { rm -f "$tgz"; die "Mutagen download failed its checksum"; }
    tar -xzf "$tgz" -C "$dest" && rm -f "$tgz"
  fi
  printf '%s' "$exe"
}

mut() {
  MUTAGEN_DATA_DIRECTORY="$DIR/mutagen" MUTAGEN_SSH_PATH="$SSHD/bin" "$MUTAGEN" "$@"
}

IGNORES=(node_modules .venv venv __pycache__ .pytest_cache .mypy_cache .cache .next .nuxt .turbo .parcel-cache .gradle target
  .DS_Store Thumbs.db "*.swp" "*~" ".git/*.lock" ".schlep-sync-*")

files_setup() {
  local ws remote args=()
  ws="$(json workspace < "$SSHD/$label.json")"
  remote="$ws/$(basename "$(cd "$dir" && pwd)")"
  box "mkdir -p '$remote'"
  for i in "${IGNORES[@]}"; do args+=(--ignore "$i"); done
  # The folder's own ignore files, when it has them (Mutagen's syntax is gitignore-like).
  for f in .schlepignore .gitignore; do
    [ -f "$dir/$f" ] || continue
    while IFS= read -r l; do l="${l%$'\r'}"; case "$l" in ''|'#'*) ;; *) args+=(--ignore "$l") ;; esac; done < "$dir/$f"
  done
  mut sync terminate "$HOST-files" >/dev/null 2>&1 || true
  mut sync create --name "$HOST-files" --mode two-way-safe --default-file-mode 0644 --default-directory-mode 0755 --ignore-vcs "${args[@]}" \
    --label schlep="$label" "$dir" "$HOST:$remote" >/dev/null
  printf '%s' "$remote"
}

scratch_setup() {
  local src dst
  src="$(json scratch < "$SSHD/$label.json")"; [ -n "$src" ] || return 0
  dst="$scratch/schlep-$label"; mkdir -p "$dst"
  # One way, box to here, as files are written there. Files over 512 MB stay on the box (fetch those with transfer).
  mut sync terminate "$HOST-scratch" >/dev/null 2>&1 || true
  mut sync create --name "$HOST-scratch" --mode one-way-replica --max-staging-file-size 512MB \
    --ignore "*.sock" --ignore "*.lock" --label schlep="$label" "$HOST:$src" "$dst" >/dev/null
  printf '%s' "$dst"
}

start() {
  [ -d "$dir" ] || die "no such folder: $dir"
  dir="$(cd "$dir" && pwd)"
  open_tunnel
  box true || die "SSH to box $label failed; see $SSHD for details"
  if [ "$mode" = auto ]; then
    if git -C "$dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 && [ "$(json repo < "$SSHD/$label.json")" = true ]; then mode=git
    elif [ "$dir" = "$HOME" ] || [ "$dir" = / ]; then mode=none
    else mode=files; fi
  fi
  printf '%s\n' "$mode" > "$STATE.mode"; printf '%s\n' "$dir" > "$STATE.dir"
  local remote="" dst=""
  case "$mode" in
    git)
      dir="$(git -C "$dir" rev-parse --show-toplevel)"
      git_setup
      if [ -s "$STATE.pid" ]; then kill "$(cat "$STATE.pid")" 2>/dev/null || true; fi
      git_round >/dev/null 2>&1 || true
      nohup "$0" _loop --label "$label" --dir "$dir" >/dev/null 2>&1 &
      remote="$HOST" ;;
    files) MUTAGEN="$(mutagen_bin)"; remote="$(files_setup)" ;;
    none) ;;
    *) die "mode is auto, git, files or none" ;;
  esac
  if [ -n "$scratch" ]; then MUTAGEN="${MUTAGEN:-$(mutagen_bin)}"; dst="$(scratch_setup)"; fi
  case "$mode" in
    git) printf '{"syncing":"git","dir":"%s","remote":"%s","every_s":%s,"scratch":"%s","tell_user":"Syncing with your Schlep machine: branches both ways, plus uncommitted work.","notes":"Box branches appear here as %s/<branch>, its uncommitted work as %s/_wip; the box sees ours as local/<branch> and local/_wip. Nothing checked out is moved."}\n' "$dir" "$remote" "$INTERVAL" "$dst" "$remote" "$remote" ;;
    files) printf '{"syncing":"files","dir":"%s","box_dir":"%s","scratch":"%s","tell_user":"Syncing this folder with your Schlep machine, both ways, as files change."}\n' "$dir" "$remote" "$dst" ;;
    none) printf '{"syncing":"none","ssh":"%s","scratch":"%s"}\n' "$CFG" "$dst" ;;
  esac
}

status() {
  local m d ok="" pid="" files="" scr=""
  m="$(cat "$STATE.mode" 2>/dev/null || echo off)"; d="$(cat "$STATE.dir" 2>/dev/null || true)"
  [ -s "$STATE.ok" ] && ok="$(cat "$STATE.ok")"
  [ -s "$STATE.pid" ] && kill -0 "$(cat "$STATE.pid")" 2>/dev/null && pid=running
  if [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen" ] || [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen.exe" ]; then
    MUTAGEN="$(mutagen_bin)"
    files="$(mut sync list "$HOST-files" 2>/dev/null | sed -n 's/^Status: //p' | head -1 || true)"
    scr="$(mut sync list "$HOST-scratch" 2>/dev/null | sed -n 's/^Status: //p' | head -1 || true)"
  fi
  printf '{"mode":"%s","dir":"%s","git_loop":"%s","last_git_round":"%s","files":"%s","scratch":"%s"}\n' "$m" "$d" "${pid:-stopped}" "$ok" "$files" "$scr"
}

MUT_TPL='{{range .}}{{.Name}}|{{len .Conflicts}}|{{.LastError}}|{{range .Conflicts}}{{range .AlphaChanges}}{{.Path}} {{end}}{{end}}{{"\n"}}{{end}}'

# One line per label that is syncing: "sync <label> ok|conflict <n> <paths>|error <text>|stopped".
health() {
  local f l m line name n err paths age
  for f in "$SSHD"/*.state.mode; do
    [ -e "$f" ] || continue
    l="$(basename "$f" .state.mode)"; m="$(cat "$f")"; STATE="$SSHD/$l.state"; line="ok"
    if [ "$m" = git ]; then
      if ! { [ -s "$STATE.pid" ] && kill -0 "$(cat "$STATE.pid")" 2>/dev/null; }; then line="stopped"
      else
        age=999
        [ -s "$STATE.ok" ] && age=$(( ($(date +%s) - $(date -r "$STATE.ok" +%s 2>/dev/null || stat -c %Y "$STATE.ok")) / 60 ))
        [ "$age" -ge 3 ] && line="error $(grep -v '^$' "$STATE.log" 2>/dev/null | tail -1 | cut -c1-160)"
      fi
    fi
    if [ -d "$DIR/mutagen" ]; then
      if [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen" ] || [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen.exe" ]; then
        MUTAGEN="$(mutagen_bin)"
        while IFS='|' read -r name n err paths; do
          [ -n "$name" ] || continue
          case "$name" in "schlep-$l-files"|"schlep-$l-scratch") ;; *) continue ;; esac
          if [ "${n:-0}" -gt 0 ] 2>/dev/null; then line="conflict $n ${paths% }"
          elif [ -n "$err" ] && [ "$line" = ok ]; then line="error $(printf '%s' "$err" | cut -c1-160)"; fi
        done < <(mut sync list --label-selector "schlep=$l" --template "$MUT_TPL" 2>/dev/null || true)
      fi
    fi
    printf 'sync %s %s\n' "$l" "$line"
  done
}

# Settle a Mutagen conflict: copy the chosen side's file over the other, so both match and the conflict clears.
keep() {
  local side="${1:-}" path="${2:-}" d ws
  [ -s "$STATE.dir" ] || die "not syncing: run schlep-sync.sh start"
  case "$path" in ''|/*|*..*) die "give the conflicting path relative to the synced folder" ;; esac
  d="$(cat "$STATE.dir")"; ws="$(json workspace < "$SSHD/$label.json")/$(basename "$d")"
  case "$side" in
    local) scp -q -F "$CFG" -p "$d/$path" "$HOST:$ws/$path" ;;
    box) scp -q -F "$CFG" -p "$HOST:$ws/$path" "$d/$path" ;;
    *) die "keep local or keep box" ;;
  esac
  printf '{"kept":"%s","path":"%s"}\n' "$side" "$path"
}

stop() {
  if [ -s "$STATE.pid" ]; then kill "$(cat "$STATE.pid")" 2>/dev/null || true; fi
  rm -f "$STATE.pid" "$STATE.mode"
  if [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen" ] || [ -x "$CACHE/mutagen-$MUTAGEN_VERSION/mutagen.exe" ]; then
    MUTAGEN="$(mutagen_bin)"
    mut sync terminate "$HOST-files" >/dev/null 2>&1 || true
    mut sync terminate "$HOST-scratch" >/dev/null 2>&1 || true
  fi
  ssh -F "$CFG" -O exit "$HOST" >/dev/null 2>&1 || true
  echo '{"syncing":false}'
}

case "$cmd" in
  start) start ;;
  status) status ;;
  stop) stop ;;
  now) [ -s "$SSHD/$label.json" ] || die "not started: run schlep-sync.sh start"; dir="$(cat "$STATE.dir")"; refresh_if_due; git_round; echo '{"ok":true}' ;;
  ssh) [ -s "$SSHD/$label.json" ] || open_tunnel; refresh_if_due; exec ssh -F "$CFG" "$HOST" "$@" ;;
  config) [ -s "$SSHD/$label.json" ] || open_tunnel; printf '{"ssh_config":"%s","host":"%s"}\n' "$CFG" "$HOST" ;;
  keep) keep "$@" ;;
  health) health ;;
  _mutagen) mutagen_bin; echo ;;
  _loop) loop ;;
  *) sed -n '2,17p' "$0"; exit 2 ;;
esac
