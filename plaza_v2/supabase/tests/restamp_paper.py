"""Runs restamp_paper.py against a stand-in server. Touches nothing live: python3 tests/restamp_paper.py"""
import http.server, json, os, subprocess, sys, threading

here = os.path.dirname(os.path.abspath(__file__))
rows, sent, agents = [], [], set()
public = "https://public.example"


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): agents.add(self.headers["User-Agent"])
    def out(self, b, code=200):
        self.log_message(); self.send_response(code); self.end_headers(); self.wfile.write(b if isinstance(b, bytes) else json.dumps(b).encode())
    def do_GET(self):
        if "/rest/" in self.path: return self.out(rows)
        if "/authenticated/verification-docs/" in self.path: return self.out(b"\xff\xd8photo")
        if self.path.endswith("good.pdf"): return self.out(b"%PDF-1.7 x")
        self.out({"error": "missing"}, 404)
    def handle_body(self):
        b = json.loads(self.rfile.read(int(self.headers["Content-Length"]))); sent.append((self.command, self.path, b))
        if "/sign/" in self.path: return self.out({"signedURL": "/object/sign/x?token=t"})
        if "/functions/" in self.path:
            return self.out({"success": True, "processedFileUrl": f"{public}/storage/v1/object/public/academic-docs/verified/good.pdf",
                             "extractedMetadata": {"courseCode": "MCB 412", "courseTitle": "t", "sessionYear": "2024/2025", "semester": ""}})
        self.out([{**rows[0], **b}])
    do_POST = do_PATCH = handle_body


srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H); api = f"http://127.0.0.1:{srv.server_port}"
threading.Thread(target=srv.serve_forever, daemon=True).start()
failed = False


def run(*a):
    sent.clear()
    r = subprocess.run([sys.executable, os.path.join(here, "..", "restamp_paper.py"), *a], capture_output=True, text=True,
                       env={"PATH": os.environ["PATH"], "API_URL": api, "PUBLIC_URL": public, "SERVICE_ROLE_KEY": "k", "NO_PROXY": "*"})
    return r.returncode, r.stdout + r.stderr


def ok(what, good):
    global failed; failed |= not good; print("ok  " if good else "FAIL", what)


rows[:] = [{"id": "1", "course_code": "MCB 412", "course_title": "Physiology", "session_year": "2024/2025 Session", "campus_id": "fulafia",
            "uploader_name": "A", "file_url": "https://old/verification-docs/x.jpg"}]
good = f"{public}/storage/v1/object/public/academic-docs/verified/good.pdf"
c, o = run("look"); ok("look gives a private link and changes nothing", c == 0 and o.startswith(public) and "token=t" in o and [s[0] for s in sent] == ["POST"])
c, o = run("stamp"); ok("stamp names the paper and leaves the row alone", c == 0 and len(sent) == 1 and sent[0][2]["fileName"] == "MCB 412 2024_2025 Physiology.jpg" and good in o)
c, o = run("apply", good); ok("apply updates the one row and prints the old link", c == 0 and sent[0][0] == "PATCH" and sent[0][1].endswith("id=eq.1") and sent[0][2]["file_url"] == good and "https://old/" in o)
c, o = run("apply", "https://elsewhere/x.pdf"); ok("apply refuses other links", c != 0 and not sent)
c, o = run("apply", good.replace("good", "gone")); ok("apply refuses a link that doesn't open", c != 0 and not sent)
rows.append(rows[0]); c, o = run("apply", good); ok("apply stops unless exactly one row matches", c != 0 and not sent)
ok("never calls itself Python, which Cloudflare refuses", agents == {"plaza-restamp/1.0"})
ok("the key is never printed", "Bearer" not in o)
sys.exit(failed)
