#!/usr/bin/env python3
"""SSH ProxyCommand for a Schlep box: stdin/stdout <-> WebSocket to the box gate's /t/<id>.

    schlep-tunnel.py <config.json>

config.json (written by schlep-sync.sh, mode 600) holds {"url": "https://<app>.fly.dev/t/<id>",
"token": "...", "headers": {...}}. What travels inside is SSH, encrypted end to end between this machine's
key and the box's sshd, so the gate and every proxy on the way only carry ciphertext. Honours HTTPS_PROXY
(CONNECT) and the CA bundle in SSL_CERT_FILE / REQUESTS_CA_BUNDLE. Python 3 standard library only.
"""
import base64, json, os, socket, ssl, sys, threading
from urllib.parse import urlsplit


def connect(cfg):
    u = urlsplit(cfg["url"])
    tls = u.scheme in ("https", "wss")
    host, port = u.hostname, u.port or (443 if tls else 80)
    proxy = (os.environ.get("HTTPS_PROXY") or os.environ.get("https_proxy") or "") if tls else ""
    no_proxy = [h.strip().lstrip(".") for h in (os.environ.get("NO_PROXY") or os.environ.get("no_proxy") or "").split(",") if h.strip()]
    if any(host == h or host.endswith("." + h) for h in no_proxy):
        proxy = ""
    if proxy:
        p = urlsplit(proxy if "://" in proxy else "http://" + proxy)
        s = socket.create_connection((p.hostname, p.port or 80), timeout=30)
        auth = ""
        if p.username:
            auth = "Proxy-Authorization: Basic %s\r\n" % base64.b64encode(("%s:%s" % (p.username, p.password or "")).encode()).decode()
        s.sendall(("CONNECT %s:%d HTTP/1.1\r\nHost: %s:%d\r\n%s\r\n" % (host, port, host, port, auth)).encode())
        head = b""
        while b"\r\n\r\n" not in head:
            b = s.recv(1)
            if not b:
                raise OSError("proxy closed the connection")
            head += b
        if b" 200" not in head.split(b"\r\n", 1)[0]:
            raise OSError("proxy refused: %s" % head.split(b"\r\n", 1)[0].decode("latin-1"))
    else:
        s = socket.create_connection((host, port), timeout=30)
    if tls:
        ctx = ssl.create_default_context(cafile=os.environ.get("SSL_CERT_FILE") or os.environ.get("REQUESTS_CA_BUNDLE") or None)
        s = ctx.wrap_socket(s, server_hostname=host)
    key = base64.b64encode(os.urandom(16)).decode()
    hdrs = {"Host": host, "Upgrade": "websocket", "Connection": "Upgrade", "Sec-WebSocket-Key": key,
            "Sec-WebSocket-Version": "13", "Authorization": "Bearer " + cfg["token"], "User-Agent": "schlep-tunnel/1"}
    hdrs.update(cfg.get("headers") or {})
    path = u.path + ("?" + u.query if u.query else "")
    s.sendall(("GET %s HTTP/1.1\r\n" % path + "".join("%s: %s\r\n" % kv for kv in hdrs.items()) + "\r\n").encode())
    head = b""
    while b"\r\n\r\n" not in head:
        b = s.recv(1)
        if not b:
            raise OSError("box gate closed the connection")
        head += b
    status = head.split(b"\r\n", 1)[0]
    if b" 101" not in status:
        raise OSError("box gate refused the tunnel: %s (run schlep-sync.sh again for a fresh token)" % status.decode("latin-1"))
    s.settimeout(None)
    return s


def frame(data, op=2):
    n = len(data)
    if n < 126:
        h = bytes([128 | op, 128 | n])
    elif n < 65536:
        h = bytes([128 | op, 128 | 126]) + n.to_bytes(2, "big")
    else:
        h = bytes([128 | op, 128 | 127]) + n.to_bytes(8, "big")
    mask = os.urandom(4)
    m = int.from_bytes((mask * (n // 4 + 1))[:n], "big")
    body = (int.from_bytes(data, "big") ^ m).to_bytes(n, "big") if n else b""
    return h + mask + body


def read_exact(f, n):
    b = f.read(n)
    if b is None or len(b) < n:
        raise EOFError
    return b


def main():
    with open(sys.argv[1]) as fh:
        cfg = json.load(fh)
    try:
        s = connect(cfg)
    except Exception as e:  # noqa: BLE001 - one clear line for ssh to show
        sys.stderr.write("schlep tunnel: %s\n" % e)
        sys.exit(1)
    lock = threading.Lock()
    out = sys.stdout.buffer

    def upstream():
        inp = sys.stdin.buffer.raw if hasattr(sys.stdin.buffer, "raw") else sys.stdin.buffer
        try:
            while True:
                d = os.read(inp.fileno(), 1 << 16)
                if not d:
                    break
                with lock:
                    s.sendall(frame(d))
            with lock:
                s.sendall(frame(b"", 8))
        except OSError:
            pass
        try:
            s.shutdown(socket.SHUT_WR)
        except OSError:
            pass

    threading.Thread(target=upstream, daemon=True).start()
    r = s.makefile("rb")
    try:
        while True:
            h = read_exact(r, 2)
            op, n = h[0] & 15, h[1] & 127
            if n == 126:
                n = int.from_bytes(read_exact(r, 2), "big")
            elif n == 127:
                n = int.from_bytes(read_exact(r, 8), "big")
            data = read_exact(r, n) if n else b""
            if op == 8:
                break
            if op == 9:
                with lock:
                    s.sendall(frame(data, 10))
            elif op in (0, 1, 2) and data:
                out.write(data)
                out.flush()
    except (EOFError, OSError):
        pass
    os._exit(0)


if __name__ == "__main__":
    main()
