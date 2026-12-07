"""Stand-in for a machine's gate /m (the real one is platform src/boxgate.ts + src/msg.ts): POST appends to inbox.jsonl
and answers like `schlep-msg deliver`; GET /m?after=n answers from outbox.jsonl, which the test writes. Checks the token."""
import http.server, json, os, sys
D = sys.argv[1]
def rows(n):
    try: return [json.loads(l) for l in open(os.path.join(D, n)) if l.strip()]
    except OSError: return []
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def ok(self):
        if self.headers.get("authorization") != "Bearer gate-tok" or self.headers.get("fly-force-instance-id") != "m1":
            self._send(401, {"error": "bad or expired message token"}); return False
        return True
    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["content-length"])))
        if not self.ok(): return
        with open(os.path.join(D, "inbox.jsonl"), "a") as f: f.write(json.dumps(body) + "\n")
        to = body.get("to")
        if to == "nobody": return self._send(200, {"id": 9, "delivered_to": [], "queued": True, "reason": "no session named nobody here", "sessions": ["Fix login"]})
        self._send(200, {"id": len(rows("inbox.jsonl")), "delivered_to": ["Fix login"]})
    def do_GET(self):
        if not self.ok(): return
        after = int(self.path.split("after=")[1]) if "after=" in self.path else 0
        r = rows("outbox.jsonl")
        self._send(200, {"messages": [x for x in r if x["seq"] > after], "last": r[-1]["seq"] if r else 0})
    def _send(self, code, v):
        b = json.dumps(v).encode()
        self.send_response(code); self.send_header("content-type", "application/json"); self.send_header("content-length", str(len(b))); self.end_headers(); self.wfile.write(b)
s = http.server.HTTPServer(("127.0.0.1", 0), H)
print(s.server_port, flush=True)
s.serve_forever()
