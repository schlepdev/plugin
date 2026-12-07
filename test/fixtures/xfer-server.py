"""Stand-in (threaded, chunks in any order) for Schlep's /x/<token> transfer endpoint: base64 chunks in at ?offset, base64 chunks out."""
import base64, http.server, json, sys, threading, urllib.parse
LOCK = threading.Lock()
DATA = bytearray(); SEALED = {}
CHUNK = 524288
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def _off(self): return int(urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query).get("offset", ["0"])[0])
    def do_PUT(self):
        b = base64.b64decode(self.rfile.read(int(self.headers["content-length"])))
        o = self._off()
        with LOCK:
            if len(DATA) < o: DATA.extend(b"\0" * (o - len(DATA)))
            DATA[o:o + len(b)] = b
        self._send({"ok": True})
    def do_POST(self):
        SEALED.update(json.loads(self.rfile.read(int(self.headers["content-length"])))); self._send({"size": len(DATA), "sealed": SEALED["sealed"]})
    def do_DELETE(self): self._send({"ok": True})
    def do_GET(self):
        o = self._off(); self._send(base64.b64encode(bytes(DATA[o:o + CHUNK])).decode(), raw=True)
    def _send(self, v, raw=False):
        body = (v if raw else json.dumps(v)).encode()
        self.send_response(200); self.send_header("content-length", str(len(body))); self.end_headers(); self.wfile.write(body)
s = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
print(s.server_port, flush=True)
s.serve_forever()
