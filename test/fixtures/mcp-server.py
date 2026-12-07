"""Stand-in for Schlep's /mcp: answers tools/call from a JSON state file the test rewrites between polls.
State: {"boxes": [...], "credit": {...} | null, "bootstrap": {"main": "running"}, "tasks": {"main": "t1 running fix"}, "gate": "http://127.0.0.1:<port>"}"""
import http.server, json, sys
STATE = sys.argv[1]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_POST(self):
        m = json.loads(self.rfile.read(int(self.headers["content-length"])))
        st = json.load(open(STATE)); name = m["params"]["name"]; a = m["params"].get("arguments", {})
        if self.headers.get("authorization") != "Bearer sch_test":
            return self._send({"jsonrpc": "2.0", "id": m["id"], "error": {"code": -32001, "message": "sign in"}})
        if name == "list_boxes":
            sc = {"items": st["boxes"]}
            if st.get("credit"): sc["credit"] = st["credit"]
        elif name == "box_stats": sc = {"bootstrap": st["bootstrap"].get(a.get("label"), "running")}
        elif name == "task_status": sc = {"label": a.get("label"), "task": None, "output": st["tasks"].get(a.get("label"), "")}
        elif name == "messages":
            st["opened"] = st.get("opened", 0) + 1; json.dump(st, open(STATE, "w"))
            sc = {"label": a.get("label"), "available": True, "url": st["gate"] + "/m", "headers": {"Authorization": "Bearer gate-tok", "fly-force-instance-id": "m1"}, "expires_at": "2099-01-01T00:00:00.000Z"}
        else: sc = {}
        self._send({"jsonrpc": "2.0", "id": m["id"], "result": {"content": [{"type": "text", "text": json.dumps(sc)}], "structuredContent": sc}})
    def _send(self, v):
        body = json.dumps(v).encode()
        self.send_response(200); self.send_header("content-type", "application/json"); self.send_header("content-length", str(len(body))); self.end_headers(); self.wfile.write(body)
s = http.server.HTTPServer(("127.0.0.1", 0), H)
print(s.server_port, flush=True)
s.serve_forever()
