"""`schlep` CLI. The Claude Code plugin's skills call this.

Config: SCHLEP_API (default https://app.schlep.dev) and SCHLEP_TOKEN, or
~/.config/schlep/token.
"""
from __future__ import annotations

import argparse
import json
import os
import sys
from pathlib import Path

from . import detect as det

TOKEN_FILE = Path.home() / ".config" / "schlep" / "token"


def _base() -> str:
    return os.environ.get("SCHLEP_API", "https://app.schlep.dev").rstrip("/")


def _token() -> str:
    return os.environ.get("SCHLEP_TOKEN") or (TOKEN_FILE.read_text().strip() if TOKEN_FILE.exists() else "")


def _save_token(token: str) -> None:
    TOKEN_FILE.parent.mkdir(parents=True, exist_ok=True)
    TOKEN_FILE.write_text(token.strip() + "\n")
    TOKEN_FILE.chmod(0o600)


def device_login(open_browser: bool = True, timeout: int = 600) -> str:
    """Browser sign-in: show a code, open the console, wait for Approve. Returns the API key."""
    import time
    import webbrowser

    import httpx

    with httpx.Client(base_url=_base(), timeout=30) as http:
        start = http.post("/auth/device/start").json()
        url = start["verification_uri_complete"]
        print(f"Opening {url}\nConfirm the code {start['user_code']} in your browser.", file=sys.stderr, flush=True)
        if open_browser:
            webbrowser.open(url)
        deadline = time.time() + min(timeout, start.get("expires_in", 600))
        while time.time() < deadline:
            time.sleep(start.get("interval", 2))
            r = http.post("/auth/device/poll", json={"device_code": start["device_code"]}).json()
            if r["status"] == "approved":
                _save_token(r["token"])
                print("Signed in. Key saved to ~/.config/schlep/token", file=sys.stderr)
                return r["token"]
            if r["status"] == "expired":
                break
    sys.exit("Sign-in timed out. Run `schlep login` again.")


def _api():
    import httpx

    token = _token() or device_login()
    return httpx.Client(base_url=_base(), headers={"Authorization": f"Bearer {token}"}, timeout=900)


def _check(r):
    if r.status_code >= 400:
        sys.exit(f"Schlep API error {r.status_code}: {r.text}")
    return r.json()


def cmd_detect(a):
    cfg = det.load_config(a.path)
    d = det.detect(a.path)
    if a.json:
        print(json.dumps({"detected": d.to_dict(), "saved_config": cfg}, indent=2))
    else:
        print(det.summary(d))
        if cfg:
            print(f"\n(saved {det.CONFIG_NAME} found; it overrides the detected values)")


def cmd_up(a):
    d = det.detect(a.path)
    cfg = (det.load_config(a.path) or {}).get("box", {})
    body = {
        "label": a.label,
        "size": a.size or cfg.get("size") or d.size,
        "repo_url": cfg.get("repo", d.repo_url),
        "branch": cfg.get("branch", d.branch),
        "setup": cfg.get("setup", d.setup),
        "cache_dirs": cfg.get("caches", d.cache_dirs),
    }
    if a.dry_run:
        print(json.dumps(body, indent=2))
        return
    if not (Path(a.path) / det.CONFIG_NAME).exists():
        d.size = body["size"]
        (Path(a.path) / det.CONFIG_NAME).write_text(det.dump_config(d))
        print(f"saved defaults to {det.CONFIG_NAME}")
    box = _check(_api().post("/v1/boxes", json=body))
    print(json.dumps(box, indent=2))


def cmd_ls(a):
    for b in _check(_api().get("/v1/boxes")):
        print(f"{b['label']:<16} {b['status']:<9} {b['size']:<9} {b['repo_url'] or ''}")


def cmd_sleep(a):
    print(json.dumps(_check(_api().post(f"/v1/boxes/{a.label}/sleep")), indent=2))


def cmd_checkpoint(a):
    print(json.dumps(_check(_api().post(f"/v1/boxes/{a.label}/checkpoint", params={"comment": a.comment})), indent=2))


def cmd_down(a):
    print(json.dumps(_check(_api().delete(f"/v1/boxes/{a.label}")), indent=2))


def cmd_me(a):
    me = _check(_api().get("/v1/me"))
    print(f"{me['github_login']}: ${me['balance_cents'] / 100:.2f} credit")


def cmd_auth(a):
    _save_token(a.token)
    print(f"saved token to {TOKEN_FILE}")


def cmd_login(a):
    if _token() and not a.force:
        print("Already signed in. Use --force to sign in again.")
        return
    device_login(open_browser=not a.no_browser)


def cmd_header(a):
    """For the plugin's MCP headersHelper: prints auth headers as JSON, or {} when signed out."""
    t = _token()
    print(json.dumps({"Authorization": f"Bearer {t}"} if t else {}))


def cmd_stats(a):
    print(json.dumps(_check(_api().get(f"/v1/boxes/{a.label}/stats")), indent=2))


def main(argv: list[str] | None = None) -> None:
    p = argparse.ArgumentParser(prog="schlep")
    sub = p.add_subparsers(dest="cmd", required=True)

    s = sub.add_parser("detect", help="show the detected environment and defaults")
    s.add_argument("--path", default=".")
    s.add_argument("--json", action="store_true")
    s.set_defaults(fn=cmd_detect)

    s = sub.add_parser("up", help="create or wake a box for this repo")
    s.add_argument("--label", default="main")
    s.add_argument("--size", choices=list(det.SIZES))
    s.add_argument("--path", default=".")
    s.add_argument("--dry-run", action="store_true")
    s.set_defaults(fn=cmd_up)

    sub.add_parser("ls", help="list boxes").set_defaults(fn=cmd_ls)
    sub.add_parser("me", help="show account and credit").set_defaults(fn=cmd_me)
    for name, fn in (("sleep", cmd_sleep), ("down", cmd_down)):
        s = sub.add_parser(name)
        s.add_argument("label", nargs="?", default="main")
        s.set_defaults(fn=fn)
    s = sub.add_parser("checkpoint")
    s.add_argument("label", nargs="?", default="main")
    s.add_argument("--comment")
    s.set_defaults(fn=cmd_checkpoint)
    s = sub.add_parser("login", help="sign in through the browser (one click)")
    s.add_argument("--force", action="store_true")
    s.add_argument("--no-browser", action="store_true")
    s.set_defaults(fn=cmd_login)
    sub.add_parser("header", help="print MCP auth headers as JSON").set_defaults(fn=cmd_header)
    s = sub.add_parser("stats", help="live box health")
    s.add_argument("label", nargs="?", default="main")
    s.set_defaults(fn=cmd_stats)
    s = sub.add_parser("auth", help="save your Schlep API token")
    s.add_argument("token")
    s.set_defaults(fn=cmd_auth)

    a = p.parse_args(argv)
    a.fn(a)


if __name__ == "__main__":
    main()
