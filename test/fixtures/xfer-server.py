"""Stand-in (threaded, chunks in any order) for Schlep's /x/<token> transfer endpoint: base64 chunks in at ?offset, base64 chunks out.
Also stands in for the box gate's direct path: raw PUT/GET at /d/<offset>[?n=], Bearer token "t0k" and a pin header required."""
import base64, http.server, json, sys, threading, urllib.parse
LOCK = threading.Lock()
DATA = bytearray(); SEALED = {}
CHUNK = 524288
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _off(self): return int(urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query).get("offset", ["0"])[0])
    def _direct(self):
        if not self.path.startswith("/d/"): return None
        if self.headers.get("authorization") != "Bearer t0k" or self.headers.get("fly-force-instance-id") != "m1":
            self.send_response(401); self.send_header("content-length", "0"); self.end_headers(); return -1
        u = urllib.parse.urlparse(self.path)
        return int(u.path[3:]), int(urllib.parse.parse_qs(u.query).get("n", ["0"])[0])
    def do_PUT(self):
        d = self._direct()
        if d == -1: return
        if d is not None:
            o = d[0]; b = self.rfile.read(int(self.headers["content-length"]))
            with LOCK:
                if len(DATA) < o: DATA.extend(b"\0" * (o - len(DATA)))
                DATA[o:o + len(b)] = b
            return self._send({"ok": True})
        b = base64.b64decode(self.rfile.read(int(self.headers["content-length"])))
        o = self._off()
        with LOCK:
            if len(DATA) < o: DATA.extend(b"\0" * (o - len(DATA)))
            DATA[o:o + len(b)] = b
        self._send({"ok": True})
    PENDING = [1]
    def do_POST(self):
        if self.path.endswith("/finish") and H.PENDING[0]:
            # first finish answers pending, like a big file on a small box; the GET poll returns the result
            H.PENDING[0] = 0; SEALED.update(json.loads(self.rfile.read(int(self.headers["content-length"])))); return self._send({"pending": True})
        SEALED.update(json.loads(self.rfile.read(int(self.headers["content-length"])))); self._send({"size": len(DATA), "sealed": SEALED["sealed"]})
    def do_DELETE(self): self._send({"ok": True})
    def do_GET(self):
        if self.path.endswith("/finish"): return self._send({"size": len(DATA), "sealed": SEALED["sealed"]})
        d = self._direct()
        if d == -1: return
        if d is not None:
            body = bytes(DATA[d[0]:d[0] + d[1]])
            self.send_response(200); self.send_header("content-length", str(len(body))); self.end_headers(); self.wfile.write(body); return
        o = self._off(); self._send(base64.b64encode(bytes(DATA[o:o + CHUNK])).decode(), raw=True)
    def _send(self, v, raw=False):
        body = (v if raw else json.dumps(v)).encode()
        self.send_response(200); self.send_header("content-length", str(len(body))); self.end_headers(); self.wfile.write(body)
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
print(s.server_port, flush=True)
s.serve_forever()
