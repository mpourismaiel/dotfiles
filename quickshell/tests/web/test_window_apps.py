#!/usr/bin/env python3
"""Which apps the Windows page calls open, in the real pill: made-up apps, real windows, real KWin.

An app is found by its desktop file, its class or the class its desktop file names, never by title or picture."""
import glob
from shell import *
COLORS = ["d9644a", "3f7fb5", "5b9a5e", "c79a3a", "8a62b8", "3a9d98"]
# id: (name, StartupWMClass). Raven names a second class, as some chat apps do. Two apps share one picture.
APPS = {"fox": ("Fox", ""), "org.demo.Raven": ("Raven", "RavenDesktop"), "org.demo.Paper": ("Paper", ""), "org.demo.Twin": ("Twin", ""), "org.demo.TwinTwo": ("Twin", ""), "org.demo.Extra": ("Extra", "")}
for i, (id, (name, wm)) in enumerate(APPS.items()):
    icon = f"/tmp/icons/{min(i, 3)}.svg"; put(icon, f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect x="4" y="4" width="56" height="56" rx="15" fill="#{COLORS[min(i, 3)]}"/><circle cx="32" cy="32" r="12" fill="#fff"/></svg>')
    put(f"{HOME}/.local/share/applications/{id}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec={HOME}/bin/started {id}\nIcon={icon}\n" + (f"StartupWMClass={wm}\n" if wm else ""))
put(HOME + "/bin/started", "#!/bin/sh\necho \"$1\" >> /out/started.log\n", 0o755)
fi = FakeInput(); fi.move(300, 900)
def app(id, title): p = subprocess.Popen(["python3", "/repo/tests/web/app.py", id, title], stdin=subprocess.PIPE, text=True, bufsize=1); time.sleep(.8); return p
def tell(p, line): p.stdin.write(line + "\n"); time.sleep(.3)
def kwin_desktops(n):
    for i in range(1, n): run("gdbus", "call", "--session", "--dest", "org.kde.KWin", "--object-path", "/VirtualDesktopManager", "--method", "org.kde.KWin.VirtualDesktopManager.createDesktop", str(i), f"Desktop {i + 1}")
kwin_desktops(6)
p = start(); time.sleep(3); os.killpg(p.pid, signal.SIGTERM); wait(lambda: not procs("qs -p"), 8)
path = glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True)[0]; kept = json.load(open(path))
kept.update(pinned=["fox", "org.demo.Raven", "org.demo.Paper", "org.demo.Twin"]); json.dump(kept, open(path, "w"))
fox = app("fox", "Front page"); raven = app("org.demo.Raven", "Chats"); start("--web"); check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(3)
# What each tile says: name, windows and the mark under the picture.
tiles = lambda: js("""[...document.querySelectorAll('.windowApps button')].map(b=>{const m=b.querySelector('.mark');return [b.title.split(' · ')[0],list(data.windows).filter(w=>w.app===+b.dataset.value).length,m?m.className:'',b.getAttribute('aria-label')]})""")
def says(name, want, t=5):  # A new window takes the keyboard, which closes the page.
    opened(); ok = wait(lambda: [x[:3] for x in tiles()] == want, t); check(name, ok, "" if ok else tiles())
O, A = "mark", "mark active"
def opened():
    if page() != "windows": ipc("windows"); wait(lambda: page() == "windows")
    time.sleep(.8)
def look(n): opened(); js(f"document.querySelectorAll('.windowApps button')[{n}].click();0"); time.sleep(.3)
opened(); shot("01-two-open", (460, 0, 1460, 700))
says("one window is enough for a mark, and the one in use has its own", [["Fox", 1, O], ["Raven", 1, A], ["Paper", 0, ""], ["Twin", 0, ""]])
# The same app under its second class: one tile, two windows.
raven2 = app("RavenDesktop", "Picture"); says("a second class of the same desktop file joins its app", [["Fox", 1, O], ["Raven", 2, A], ["Paper", 0, ""], ["Twin", 0, ""]])
shot("02-two-classes", (460, 0, 1460, 700))
two = app("org.demo.TwinTwo", "Same picture"); says("another app with the same name and picture stays apart", [["Fox", 1, O], ["Raven", 2, O], ["Paper", 0, ""], ["Twin", 0, ""], ["Twin", 1, A]])
extra = app("org.demo.Extra", "Not pinned"); stray = app("nobody.knows", "No desktop file")
says("apps that are not pinned have marks too", [["Fox", 1, O], ["Raven", 2, O], ["Paper", 0, ""], ["Twin", 0, ""], ["Twin", 1, O], ["Extra", 1, O], ["nobody.knows", 1, A]]); shot("03-extras", (460, 0, 1460, 700))
# The page stays on the app that is looked at, also when one before it goes away.
look(5); two.stdin.close()
says("a closed app that is not pinned leaves", [["Fox", 1, O], ["Raven", 2, O], ["Paper", 0, ""], ["Twin", 0, ""], ["Extra", 1, O], ["nobody.knows", 1, A]]); check("and the page still shows the same app", js("root.querySelector('.windowApps .picked').title").startswith("Extra"), text())
# Minimized, on another desktop, more windows, a new title, and closed.
look(0); n = js("root.querySelector('.windowRow').dataset.value"); js(f"send('windowAction',{{id:{n},verb:'minimize'}});0")
check("a minimized window still counts as open", wait(lambda: tiles()[0][2] == O and "minimized" in tiles()[0][3], 5), tiles()[0]); js(f"send('windowAction',{{id:{n},verb:'minimize'}});0"); wait(lambda: "minimized" not in tiles()[0][3], 5)
js(f"send('windowAction',{{id:{n},verb:'move',destination:4}});0"); check("so does one on another desktop", wait(lambda: "Desktop 4" in text() and tiles()[0][2] == O, 5), text())
tell(fox, "new Second page"); time.sleep(.5); look(0); check("more windows are counted", wait(lambda: tiles()[0][1] == 2 and js("root.querySelector('.windowApps sup')?.textContent") == "2", 5), tiles()); size = js("root.offsetHeight"); tell(fox, "close"); check("and the page gets lower when one closes", wait(lambda: js("root.offsetHeight") < size and tiles()[0][1] == 1, 5), [size, js("root.offsetHeight")])
fox.stdin.close(); check("a closed pin has no mark, also while it is looked at", wait(lambda: tiles()[0][1:3] == [0, ""] and js("root.querySelector('.windowApps .picked').title").startswith("Fox"), 5), tiles()); shot("04-closed", (460, 0, 1460, 700))
paper = app("org.demo.Paper", "Draft"); opened(); check("one that starts gets its mark", wait(lambda: tiles()[2][1:3] == [1, A], 5), tiles())
opened(); r = rect(".windowApps button"); fi.click(*r[:2]); time.sleep(.3); r = rect("[data-action=launch]"); check("a closed pin can be started", r is not None); r and fi.click(*r[:2]); check("with one click", wait(lambda: os.path.exists(OUT + "started.log") and "fox" in open(OUT + "started.log").read(), 5)); check("and the page closes", wait(lambda: page() == "idle"))
look(1); fi.key(ENTER); check("Return goes to the window", wait(lambda: page() == "idle")); time.sleep(.6); opened(); check("which then is the one in use", wait(lambda: tiles()[1][2] == A, 5), tiles())
bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and ("WebPill" in l or "init.qml" in l) and "File does not exist" not in l]; check("no warnings", not bad, bad[:5]); finish()
