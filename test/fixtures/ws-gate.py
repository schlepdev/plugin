#!/usr/bin/env python3
"""Stand-in for the box gate's /t/<id>: WebSocket (token-checked) <-> a TCP port. Prints its port."""
import base64, hashlib, socket, socketserver, sys, threading

TOKEN, TARGET = sys.argv[1], int(sys.argv[2])

def frame(op, d):
    n = len(d)
    h = bytes([128 | op, n]) if n < 126 else bytes([128 | op, 126]) + n.to_bytes(2, "big") if n < 65536 else bytes([128 | op, 127]) + n.to_bytes(8, "big")
    return h + d

class H(socketserver.StreamRequestHandler):
    def handle(self):
        r = self.rfile
        line = r.readline()
        hdrs = {}
        while True:
            l = r.readline()
            if l in (b"\r\n", b""):
                break
            k, _, v = l.decode().partition(":")
            hdrs[k.strip().lower()] = v.strip()
        if not line.startswith(b"GET /t/") or hdrs.get("authorization") != "Bearer " + TOKEN:
            self.wfile.write(b"HTTP/1.1 401 Unauthorized\r\nContent-Length: 0\r\n\r\n")
            return
        acc = base64.b64encode(hashlib.sha1((hdrs["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        self.wfile.write(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: %s\r\n\r\n" % acc).encode())
        self.wfile.flush()
        up = socket.create_connection(("127.0.0.1", TARGET))
        c = self.connection
        def down():
            try:
                while True:
                    d = up.recv(65536)
                    if not d:
                        break
                    c.sendall(frame(2, d))
                c.sendall(frame(8, b""))
            except OSError:
                pass
        threading.Thread(target=down, daemon=True).start()
        while True:
            h = r.read(2)
            if len(h) < 2:
                break
            op, n = h[0] & 15, h[1] & 127
            if n == 126:
                n = int.from_bytes(r.read(2), "big")
            elif n == 127:
                n = int.from_bytes(r.read(8), "big")
            m = r.read(4)
            d = r.read(n)
            d = (int.from_bytes(d, "big") ^ int.from_bytes((m * (n // 4 + 1))[:n], "big")).to_bytes(n, "big") if n else b""
            if op == 8:
                break
            up.sendall(d)
        up.close()

class S(socketserver.ThreadingTCPServer):
    daemon_threads = True

s = S(("127.0.0.1", 0), H)
print(s.server_address[1], flush=True)
s.serve_forever()
