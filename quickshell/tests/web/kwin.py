"""Input, captures and process control for the tests. Runs only inside rig.sh."""
import json, os, socket, struct, subprocess, threading, time
import gi
from gi.repository import Gio, GLib
from PIL import Image
OUT = "/out/"

class FakeInput:
    """org_kde_kwin_fake_input spoken directly to the private KWin."""
    def __init__(s):
        s.k = socket.socket(socket.AF_UNIX); s.k.connect("/tmp/run/wl-pill"); s.buf = b""
        s.req(1, 1, struct.pack("I", 2)); s.req(1, 0, struct.pack("I", 3)); names = {}
        done = False
        while not done:
            for o, op, d in s.read():
                if o == 2 and op == 0:
                    n, l = struct.unpack_from("II", d); names[d[8:8 + l - 1].decode()] = (n, struct.unpack_from("I", d, 8 + (l + 3) // 4 * 4)[0])
                if o == 3: done = True
        s.globals = names; n, v = names["org_kde_kwin_fake_input"]; i = b"org_kde_kwin_fake_input\0"; i += b"\0" * (-len(i) % 4)
        s.req(2, 0, struct.pack("II", n, 24) + i + struct.pack("II", min(v, 4), 4))
        st = lambda t: struct.pack("I", len(t) + 1) + t.encode() + b"\0" * (4 - len(t) % 4)
        s.req(4, 0, st("test") + st("test")); s.x = s.y = 0
    def req(s, o, op, d=b""): s.k.sendall(struct.pack("IHH", o, op, 8 + len(d)) + d)
    def read(s):
        s.buf += s.k.recv(65536); out = []
        while len(s.buf) >= 8:
            o, op, n = struct.unpack_from("IHH", s.buf)
            if len(s.buf) < n: break
            out.append((o, op, s.buf[8:n])); s.buf = s.buf[n:]
        return out
    def move(s, x, y, steps=1, dt=.008):
        for i in range(1, steps + 1):
            s.req(4, 9, struct.pack("ii", int((s.x + (x - s.x) * i / steps) * 256), int((s.y + (y - s.y) * i / steps) * 256)))
            if steps > 1: time.sleep(dt)
        s.x, s.y = x, y
    def button(s, down, b=0x110): s.req(4, 2, struct.pack("II", b, down))
    def click(s, x, y): s.move(x, y, 4); time.sleep(.05); s.button(1); time.sleep(.04); s.button(0); time.sleep(.05)
    def key(s, *codes):
        for c in codes: s.req(4, 10, struct.pack("II", c, 1))
        time.sleep(.02)
        for c in reversed(codes): s.req(4, 10, struct.pack("II", c, 0))
        time.sleep(.03)
    def type(s, t):
        for c in t: s.key(KEYS[c])
    def scroll(s, d): s.req(4, 3, struct.pack("Ii", 0, int(d * 256)))
KEYS = dict(zip("qwertyuiop", range(16, 26))) | dict(zip("asdfghjkl", range(30, 39))) | dict(zip("zxcvbnm", range(44, 51))) | dict(zip("1234567890", range(2, 12))) | {" ": 57, "*": 55, "-": 74, "+": 78}
ESC, TAB, ENTER, UP, DOWN, LEFT, RIGHT, META = 1, 15, 28, 103, 108, 105, 106, 125

def ask(q=None):
    k = socket.socket(socket.AF_UNIX); k.settimeout(20); k.connect("/tmp/probe.sock"); k.sendall((json.dumps(q or {}) + "\n").encode()); return json.loads(k.makefile().readline())
js = lambda code: ask({"js": code})
def state():
    try: return ask()
    except (OSError, ValueError): return {}  # Not up yet, or it went away in the middle of the answer.
def rows(f):
    try: return [json.loads(l) for l in open(f)]
    except FileNotFoundError: return []

class Pill:
    """The host with a pipe, as WebPill.qml has it. said holds every line it wrote."""
    def __init__(s, prefs=None, screen=None, probe=True, args=()):
        s.said = []
        s.p = subprocess.Popen(["python3", "/repo/tests/web/probe.py" if probe else "/repo/pill/webhost.py", *args], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(OUT + "host.err", "a"), text=True, bufsize=1)
        threading.Thread(target=lambda: [s.said.append(json.loads(l)) for l in s.p.stdout], daemon=True).start()
        s.send(start=prefs or {}, screen=screen or {"name": "1", "x": 0, "y": 0, "width": 1920, "height": 1080})
        if not wait(lambda: s.got("up"), 20): raise SystemExit("never up:\n" + open(OUT + "host.err").read()[-3000:])
        s.send(set=DATA); time.sleep(.8)
    def send(s, **line): s.p.stdin.write(json.dumps(line) + "\n"); s.p.stdin.flush()
    def got(s, event, **more): return [m for m in s.said if m["event"] == event and all(m.get(k) == v for k, v in more.items())]
    def show(s, page, pause=.9): s.send(show=page); time.sleep(pause)
    def stop(s): s.p.stdin.close(); return s.p.wait(5)
def desk(*more): p = subprocess.Popen(["python3", "/repo/tests/web/desk.py", OUT + "desk.log", *more]); time.sleep(1.2); return p
# Made-up data. No real names, accounts or messages.
NOW = time.time()
DATA = {"entries": [{"kind": "task", "title": "Water the plants", "date": time.strftime("%Y-%m-%d")}], "journal": {"zones": ["Europe/Lisbon", "Asia/Tokyo", "America/New_York"], "memos": ["Try the new recipe"]},
  "alerts": [{"id": "1", "app": "Chat", "title": "Robin", "text": "Lunch at one?", "opens": "Open", "at": NOW - 240}, {"id": "2", "app": "Mail", "title": "Library", "text": "Your book is ready.", "at": NOW - 900}], "later": [],
  "battery": {"level": 82, "source": "Battery", "charging": False, "full": False}, "volume": 46, "capture": True, "focus": {}, "private": False,
  "apps": ["Files", "Terminal"], "running": [2, 1], "icons": ["system-file-manager", "utilities-terminal"], "extras": [], "desktops": [{"id": 1, "regular": True}, {"id": 2, "regular": True}], "spaces": [1, 2], "focused": 1,
  "windows": [{"id": 11, "app": 1, "title": "Documents", "desktop": "1", "spaces": [1]}, {"id": 12, "app": 2, "title": "~/project", "desktop": "2", "spaces": [2]}]}
bus = None
def shot(name=None, crop=None, output=None):
    global bus
    bus = bus or Gio.bus_get_sync(Gio.BusType.SESSION)
    r, w = os.pipe(); fds = Gio.UnixFDList.new(); i = fds.append(w); os.close(w)
    opts = {"native-resolution": GLib.Variant("b", True), "include-cursor": GLib.Variant("b", False)}
    meth, args = ("CaptureScreen", GLib.Variant("(sa{sv}h)", (output, opts, i))) if output else ("CaptureWorkspace", GLib.Variant("(a{sv}h)", (opts, i)))
    res, _ = bus.call_with_unix_fd_list_sync("org.kde.KWin.ScreenShot2", "/org/kde/KWin/ScreenShot2", "org.kde.KWin.ScreenShot2", meth, args, None, 0, 10000, fds, None)
    fds = None; m = res.unpack()[0]; need = m["stride"] * m["height"]; d = b""
    with os.fdopen(r, "rb") as f: d = f.read(need)
    im = Image.frombuffer("RGBA", (m["width"], m["height"]), d, "raw", "RGBA" if m["format"] in (16, 17, 18) else "BGRA", m["stride"], 1).convert("RGB")
    global fmt; fmt = m["format"]
    if crop: im = im.crop(crop)
    if name: im.save(OUT + name + ".png")
    return im
results = []
def check(name, ok, note=""):
    results.append((bool(ok), name, note)); print(("PASS " if ok else "FAIL ") + name + (" · " + str(note).replace("\n", " / ")[:300 if ok else 1500] if note != "" else ""), flush=True)
def finish():
    bad = [r for r in results if not r[0]]; print(f"DONE {len(results)} checks, {len(bad)} failed", flush=True); raise SystemExit(bool(bad))
def wait(fn, t=3):
    """What fn says once it is true, or its last answer. A page that is just loading again is not an answer."""
    end = time.time() + t
    while True:
        try: v = fn()
        except (OSError, ValueError): v = None
        if v or time.time() > end: return v
        time.sleep(.05)
def rect(sel):
    return js(f"(()=>{{const e=document.querySelector({json.dumps(sel)});if(!e)return null;const r=e.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2,r.width,r.height]}})()")
