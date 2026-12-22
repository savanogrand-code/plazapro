#!/usr/bin/env python3
"""Stamps the one study paper whose file sits in the private ID bucket, and points its row at the stamped copy.

Run on the server, one step at a time. The private file is only read: it isn't moved, changed or made public.
Give the service key through the environment (never on the command line, in chat or in the log):

  export SERVICE_ROLE_KEY=...            # from the server's .env
  python3 restamp_paper.py look          # a private link, good for 10 minutes: Jef checks it's an exam paper
  python3 restamp_paper.py stamp         # makes the stamped copy and prints its public link: Jef checks it
  python3 restamp_paper.py apply <link>  # points the row at it; prints the old link, for undo
"""
import base64, json, os, sys, urllib.error, urllib.parse, urllib.request

# PUBLIC is for links people open. API_URL can be an internal address, such as http://localhost:8000
PUBLIC = os.environ.get("PUBLIC_URL", "https://api.plazapro.shop").rstrip("/")
API = os.environ.get("API_URL", PUBLIC).rstrip("/")
KEY = os.environ.get("SERVICE_ROLE_KEY", "")
BUCKET = "verification-docs"
STAMPED = f"{PUBLIC}/storage/v1/object/public/academic-docs/verified/"


def call(method, path, body=None, headers=None, raw=False):
    req = urllib.request.Request(API + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"apikey": KEY, "Authorization": f"Bearer {KEY}", "Content-Type": "application/json",
                                          # Cloudflare refuses Python's own name (error 1010)
                                          "User-Agent": "plaza-restamp/1.0", **(headers or {})})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            data = r.read()
    except urllib.error.HTTPError as e:
        sys.exit(f"{method} {path.split('?')[0]} failed: {e.code} {e.read()[:300].decode(errors='replace')}")
    return data if raw else json.loads(data or b"null")


def row():
    q = urllib.parse.urlencode({"select": "id,course_code,course_title,session_year,campus_id,uploader_name,file_url", "file_url": f"like.*/{BUCKET}/*"})
    rows = call("GET", f"/rest/v1/academic_materials?{q}")
    if len(rows) != 1:
        sys.exit(f"Expected 1 row that links to a private file, found {len(rows)}. Nothing was changed.")
    return rows[0]


def path_of(m):
    return m["file_url"].split(f"/{BUCKET}/", 1)[1]


def look():
    print(PUBLIC + "/storage/v1" + call("POST", f"/storage/v1/object/sign/{BUCKET}/{path_of(row())}", {"expiresIn": 600})["signedURL"])


def stamp():
    m = row()
    data = call("GET", f"/storage/v1/object/authenticated/{BUCKET}/{path_of(m)}", raw=True)
    name = f"{m['course_code']} {m['session_year'].split()[0].replace('/', '_')} {m['course_title']}.jpg"
    r = call("POST", "/functions/v1/process-academic-material", {
        "fileBase64": base64.b64encode(data).decode(), "fileName": name, "campusId": m["campus_id"],
        "uploaderName": m["uploader_name"], "allowDuplicate": True})
    if not r.get("success") or not r["processedFileUrl"].startswith(STAMPED):
        sys.exit(f"Not stamped: {r}")
    d = r["extractedMetadata"]
    print("Printed on the paper:", d["courseCode"], "|", d["courseTitle"], "|", d["sessionYear"], d["semester"])
    print("Stamped copy:", r["processedFileUrl"])
    print("Nothing in the app has changed yet. If it looks right, run: apply <that link>")


def apply(link):
    if not link.startswith(STAMPED):
        sys.exit(f"That isn't a stamped copy; it must start with {STAMPED}")
    pdf = call("GET", link[len(PUBLIC):], raw=True)
    if not pdf.startswith(b"%PDF-"):
        sys.exit("That link doesn't open a PDF. Nothing was changed.")
    m = row()
    done = call("PATCH", f"/rest/v1/academic_materials?id=eq.{m['id']}", {
        "file_url": link, "file_format": "PDF", "file_size": f"{len(pdf) / 1024:.1f} KB", "has_watermark": True,
    }, {"Prefer": "return=representation"})
    print(f"Updated {len(done)} row ({m['course_code']}). Old link, for undo: {m['file_url']}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if not KEY:
        sys.exit("Set SERVICE_ROLE_KEY first.")
    if args == ["look"]: look()
    elif args == ["stamp"]: stamp()
    elif len(args) == 2 and args[0] == "apply": apply(args[1])
    else: sys.exit(__doc__)
