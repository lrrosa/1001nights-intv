#!/usr/bin/env python3
"""
1001 Nights Adventure - visual level editor (local web app).

    python editor/server.py [--port 8611] [--no-browser]

Serves the editor at http://127.0.0.1:8611/ and opens it in the browser.
Only this computer can reach it (it listens on 127.0.0.1); requests from
other web sites are refused (Host / Origin checks), so a page you visit
cannot save levels or start programs through it.
"""
import argparse, json, mimetypes, os, socket, subprocess, sys, threading, traceback, webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import core  # noqa: E402

STATIC = os.path.join(HERE, "static")
PORT = None
mimetypes.add_type("application/wasm", ".wasm")   # the in-page player (static/play/)


def web_player_built():
    return os.path.isfile(os.path.join(STATIC, "play", "jzintv_web.wasm"))


def rom_file(q):
    """GET /api/rom?build=test&ext=rom -- a built ROM for the in-page player"""
    name = q.get("build", ["test"])[0]
    ext = q.get("ext", ["rom"])[0]
    if not name.replace("-", "").replace("_", "").isalnum() or ext not in ("rom", "bin", "cfg"):
        raise core.EditorError("bad ROM request")
    path = os.path.join(core.BUILD, name, "nights." + ext)
    if not os.path.isfile(path):
        raise core.EditorError("not built yet: %s/nights.%s" % (name, ext))
    with open(path, "rb") as f:
        return f.read()


def open_folder(path):
    if os.name == "nt":
        os.startfile(path)                      # noqa: S606 (local folder)
    elif sys.platform == "darwin":
        subprocess.Popen(["open", path])
    else:
        subprocess.Popen(["xdg-open", path])


def api_get(path, q):
    if path == "/api/info":
        return dict(tiles=core.TILES, mods=core.MODS, themes=core.THEMES,
                    limits=dict(rooms=core.MAX_ROOMS, objects=core.MAX_OBJS, gates=core.MAX_GATES),
                    coco=core.has_coco(),
                    tools=core.tools_status(), reference=core.reference_text(),
                    webplayer=web_player_built())
    if path == "/api/gfx":
        return core.gfx()
    if path == "/api/levels":
        return dict(levels=core.list_levels(), campaigns=core.list_campaigns())
    if path == "/api/level":
        return core.load_level(q.get("id", [""])[0])
    raise core.EditorError("unknown request " + path)


def _start(body):
    s = body.get("start")
    if s is None:
        return None
    R, C, f = (int(x) for x in s)
    return (R, C, f)


def api_post(path, body):
    machine = body.get("machine", core.INTV)
    if path == "/api/coco/rooms":
        return dict(rooms=[core.b64(b) for b in core.coco_rooms(body["rooms"])])
    if path == "/api/level/save":
        model = body["model"]
        lid = body.get("id") or core.new_level_id(model.get("header", {}).get("name", "level"))
        core.save_level(lid, model)
        return dict(id=lid, levels=core.list_levels())
    if path == "/api/level/new":
        model = core.blank_model(body.get("name") or "MY LEVEL", body.get("theme") or "dungeon",
                                 int(body.get("w", 2)), int(body.get("h", 1)))
        lid = core.new_level_id(model["header"]["name"])
        core.save_level(lid, model)
        return dict(id=lid, levels=core.list_levels())
    if path == "/api/level/delete":
        core.delete_level(body["id"])
        return dict(levels=core.list_levels())
    if path == "/api/validate":
        if body.get("model") is None:
            return core.validate(level=body["id"], num=int(body.get("num", 1)), machine=machine)
        return core.validate(model=body["model"], num=int(body.get("num", 1)), machine=machine)
    if path == "/api/test":
        r = core.build([dict(id=body.get("id"), model=body["model"])], name="test", test=True,
                       start=_start(body), machine=machine)
        r["build"] = "test"
        if r["ok"] and body.get("run", True):
            r["run"] = core.run_rom(r["rom"], machine)
        return r
    if path == "/api/snapshot":
        r = core.build([dict(id=body.get("id"), model=body["model"])], name="snapshot", test=True,
                       start=_start(body), machine=machine)
        if not r["ok"]:
            return r
        # (on the CoCo without the time left, which shows over the room's top)
        look = "wait 1\npoke msgtmr 1\nwait 3\nshot" if core.is_coco(machine) else "wait 2\nshot"
        p = core.playtest(r["dir"], body.get("script", look), machine=machine)
        return dict(ok=True, shots=[core.b64(s) for s in p["shots"]])
    if path == "/api/campaign/save":
        cid = core.save_campaign(body.get("id"), body.get("name") or "My campaign", body["levels"])
        return dict(id=cid, campaigns=core.list_campaigns())
    if path == "/api/campaign/delete":
        core.delete_campaign(body["id"])
        return dict(campaigns=core.list_campaigns())
    if path == "/api/campaign/build":
        r = core.build_campaign(body["id"], machine)
        if r["ok"]:
            r["build"] = os.path.basename(r["dir"])
        if r["ok"] and body.get("run"):
            r["run"] = core.run_rom(r["rom"], machine)
        return r
    if path == "/api/open-folder":
        what = body.get("what")
        target = {"build": core.BUILD, "mylevels": os.path.join(core.ROOT, core.USER_DIR)}.get(what)
        if not target:
            raise core.EditorError("unknown folder")
        os.makedirs(target, exist_ok=True)
        open_folder(target)
        return dict(ok=True)
    raise core.EditorError("unknown request " + path)


class Handler(BaseHTTPRequestHandler):
    server_version = "NightsEditor/1.0"

    def log_message(self, fmt, *args):         # quiet console: errors only
        msg = fmt % args
        if '" 2' not in msg and '" 3' not in msg:
            sys.stderr.write(msg + "\n")

    def _allowed(self):
        host = (self.headers.get("Host") or "").lower()
        ok_hosts = {"127.0.0.1:%d" % PORT, "localhost:%d" % PORT}
        if host not in ok_hosts:
            return False
        origin = self.headers.get("Origin")
        if origin and urlparse(origin).netloc.lower() not in ok_hosts:
            return False
        return True

    def _send(self, code, data, ctype="application/json; charset=utf-8"):
        if not isinstance(data, (bytes, bytearray)):
            data = json.dumps(data).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if not self._allowed():
            return self._send(403, dict(error="forbidden"))
        u = urlparse(self.path)
        if u.path == "/api/rom":
            try:
                return self._send(200, rom_file(parse_qs(u.query)), "application/octet-stream")
            except core.EditorError as e:
                return self._send(404, dict(error=str(e)))
        if u.path.startswith("/api/"):
            return self._api(lambda: api_get(u.path, parse_qs(u.query)))
        rel = "index.html" if u.path in ("/", "") else u.path.lstrip("/")
        full = os.path.normpath(os.path.join(STATIC, rel))
        if not full.startswith(STATIC + os.sep) or not os.path.isfile(full):
            return self._send(404, dict(error="not found"))
        ctype = mimetypes.guess_type(full)[0] or "application/octet-stream"
        if ctype.startswith("text/") or ctype.endswith("javascript"):
            ctype += "; charset=utf-8"
        with open(full, "rb") as f:
            self._send(200, f.read(), ctype)

    def do_POST(self):
        if not self._allowed():
            return self._send(403, dict(error="forbidden"))
        if not (self.headers.get("Content-Type") or "").startswith("application/json"):
            return self._send(415, dict(error="JSON only"))
        n = int(self.headers.get("Content-Length") or 0)
        if n > 2_000_000:
            return self._send(413, dict(error="too big"))
        try:
            body = json.loads(self.rfile.read(n) or b"{}")
        except ValueError:
            return self._send(400, dict(error="bad JSON"))
        u = urlparse(self.path)
        self._api(lambda: api_post(u.path, body))

    def _api(self, fn):
        try:
            self._send(200, fn())
        except (core.EditorError, core.LV.LevelError, KeyError, ValueError, TypeError) as e:
            self._send(400, dict(error=str(e)))
        except Exception as e:                  # report, keep serving
            traceback.print_exc()
            self._send(500, dict(error="%s: %s" % (type(e).__name__, e)))


def free_port(p):
    for port in range(p, p + 20):
        with socket.socket() as s:
            try:
                s.bind(("127.0.0.1", port))
                return port
            except OSError:
                continue
    raise SystemExit("no free port near %d" % p)


def main():
    global PORT
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--port", type=int, default=core.config().get("port", 8611))
    ap.add_argument("--no-browser", action="store_true")
    a = ap.parse_args()
    PORT = free_port(a.port)
    srv = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    url = "http://127.0.0.1:%d/" % PORT
    print("1001 Nights level editor: %s   (Ctrl+C to stop)" % url)
    for k, v in core.tools_status().items():
        if not v["found"] and v["machine"] == core.INTV:     # (the CoCo's: when it is chosen)
            print("  warning: %s not found at %s -- set it in editor/config.json" % (k, v["path"]))
    if not a.no_browser:
        threading.Timer(0.6, lambda: webbrowser.open(url)).start()
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
