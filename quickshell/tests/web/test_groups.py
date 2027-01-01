#!/usr/bin/env python3
"""Which windows make one app, in the real pill, for window facts that a made-up app cannot have on Wayland.

KWin's place is taken by lines in a file: the class, desktop file and icon name of each window, as winbridge.py
reports them. Everything after that is real, in the web pill and the native one."""
import glob
from shell import *
# Three apps with one class and one icon name. Mark is also an icon name that belongs to nobody in particular.
APPS = {"org.demo.One": "One", "org.demo.Two": "Two", "org.demo.Three": "Three", "mark": "Mark", "solo": "Solo", "org.demo.SameA": "Same", "org.demo.SameB": "Same"}
for id, name in APPS.items(): put(f"{HOME}/.local/share/applications/{id}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec={HOME}/bin/started {id}\nIcon=shared-icon\n" + ("StartupWMClass=SoloClass\n" if id == "solo" else ""))
put(PILL + "/winbridge.py", """import json, sys, time
last = None
while True:
    try: now = open('/tmp/windows.json').read()
    except OSError: now = ''
    if now and now != last: print(now, flush=True); last = now
    time.sleep(.05)
""")
def windows(*rows, active=0):
    """Each row: desktop file, class, icon name."""
    wins = [{"id": f"0_{{w{i}}}", "uuid": f"{{w{i}}}", "title": "Same title", "icon": ic, "cls": c, "dfile": d, "seq": i, "desk": "", "min": False, "max": False} for i, (d, c, ic) in enumerate(rows)]
    put("/tmp/next.json", json.dumps({"active": wins[active]["uuid"] if wins else "", "fullscreen": False, "screen": "", "windows": wins})); os.replace("/tmp/next.json", "/tmp/windows.json"); time.sleep(.4)
put(HOME + "/bin/started", "#!/bin/sh\necho \"$1\" >> /out/started.log\n", 0o755); started = lambda: open(OUT + "started.log").read().split() if os.path.exists(OUT + "started.log") else []
windows(); p = start(); time.sleep(3); os.killpg(p.pid, signal.SIGTERM); wait(lambda: not procs("qs -p"), 8)
path = glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True)[0]; kept = json.load(open(path)); PINS = ["org.demo.Two", "org.demo.One", "mark", "solo"]; kept.update(pinned=PINS); json.dump(kept, open(path, "w"))
# Both bars ask KWin for a window through gdbus. This one writes down which, and asks nobody.
put(HOME + "/bin/gdbus", "#!/bin/sh\necho \"$*\" >> /out/gdbus.log\n", 0o755); asked = lambda: open(OUT + "gdbus.log").read() if os.path.exists(OUT + "gdbus.log") else ""
shell = start("--web"); check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(2); ipc("windows"); wait(lambda: page() == "windows")
# Two, One, Mark and Solo are pinned, in that order; what follows is open and not pinned.
tiles = lambda: js("""[...document.querySelectorAll('.windowApps button')].map(b=>{const w=list(data.windows).filter(w=>w.app===+b.dataset.value);return [b.title.split(' · ')[0],w.length,(b.querySelector('.mark')?.className||'').replace('mark','on').replace('on active','in use')]})""")
def says(name, *want): want = [list(w) for w in want]; ok = wait(lambda: tiles() == want, 4); check(name, ok, "" if ok else {"want": want, "is": tiles()})
NO = lambda *names: [(n, 0, "") for n in names]
ONE, TWO, THREE = (("org.demo." + n, "Shared", "shared-icon") for n in ("One", "Two", "Three"))
windows(ONE, TWO, active=1); says("two desktop files with one class are two apps", ("Two", 1, "in use"), ("One", 1, "on"), *NO("Mark", "Solo")); shot("01-one-class", (460, 0, 1460, 500))
windows(TWO, ONE); says("whichever opened first", ("Two", 1, "in use"), ("One", 1, "on"), *NO("Mark", "Solo"))
windows(ONE); says("one of them alone lights only its own pin", *NO("Two"), ("One", 1, "in use"), *NO("Mark", "Solo"))
windows(("org.demo.One", "", "shared-icon"), ("org.demo.Two", "", "shared-icon")); says("nor does a shared icon without a class join them", ("Two", 1, "on"), ("One", 1, "in use"), *NO("Mark", "Solo"))
windows(ONE, THREE, ONE, TWO, active=1); says("with one that is not pinned, and two windows of another", ("Two", 1, "on"), ("One", 2, "on"), *NO("Mark", "Solo"), ("Three", 1, "in use"))
js("document.querySelectorAll('.windowApps button')[4].click();0"); windows(THREE); time.sleep(.3); check("the page stays on an app when the others of its class close", js("root.querySelector('.windowApps .picked').title").startswith("Three"), tiles())
windows(("", "", "mark")); wait(lambda: len(tiles()) == 5, 4); t = tiles(); check("an icon alone lights no pin", t[:4] == [list(x) for x in NO("Two", "One", "Mark", "Solo")] and t[4][1:] == [1, "in use"], t)
windows(("", "", "mark"), ("", "", "mark")); wait(lambda: len(tiles()) == 6, 4); t = tiles(); check("two such windows with one icon stay two", [x[1:] for x in t[4:]] == [[1, "in use"], [1, "on"]] and not any(x[1] for x in t[:4]) and "Mark" not in [x[0] for x in t[4:]], t)
windows(("", "", "mark"), ("mark", "mark", "mark"), active=1); wait(lambda: tiles()[2][1] == 1, 4); t = tiles(); check("nor joins the app whose class is that word", t[2] == ["Mark", 1, "in use"] and len(t) == 5 and t[4][1] == 1, t)
windows(("", "unknown", "mark")); wait(lambda: len(tiles()) == 5, 4); t = tiles(); check("nor does it for a class that nobody knows", t[2] == ["Mark", 0, ""] and t[4][1] == 1, t)
windows(("", "SoloClass", ""), ("solo", "other", "")); says("one desktop file with two classes is one app", *NO("Two", "One", "Mark"), ("Solo", 2, "in use"))
windows(("", "solo", "shared-icon")); says("a class alone is enough when it leads to a desktop file", *NO("Two", "One", "Mark"), ("Solo", 1, "in use"))
windows(ONE, ("", "Shared", "")); says("a window with only the class goes to the one app that has it", *NO("Two"), ("One", 2, "in use"), *NO("Mark", "Solo"))
windows(("", "Shared", ""), ONE); says("also when it opened first", *NO("Two"), ("One", 2, "in use"), *NO("Mark", "Solo"))
windows(ONE, TWO, ("", "Shared", "")); wait(lambda: len(tiles()) == 5, 4); t = tiles(); check("but to neither when two apps have it", [x[1] for x in t] == [1, 1, 0, 0, 1], t)
windows(("", "loose", ""), ("", "Loose", ""), ("", "", "")); wait(lambda: len(tiles()) == 6, 4); check("windows of an unknown class still go together", [x[1] for x in tiles()] == [0, 0, 0, 0, 2, 1], tiles())
# Clicks go to the window that is shown. The native panel reads the same groups.
windows(ONE, TWO); time.sleep(.3); js("document.querySelectorAll('.windowApps button')[0].click();0"); time.sleep(.2); check("each app shows its own window", js("root.querySelectorAll('.windowRow').length") == 1)
fi = FakeInput(); r = rect(".windowRow"); fi.click(*r[:2]); check("and a click goes to that one", wait(lambda: "krunner1.Run 0_{w1}" in asked(), 4) and "0_{w0}" not in asked(), asked())
check("the pins keep their order", json.load(open(path))["pinned"] == PINS)
# ---- two pins with one name ----
# Whatever the host sends, the page stays on the pin that was chosen: its frame, its windows and what Return does.
pins = lambda: json.load(open(path))["pinned"]
def pin(id, on): js(f"send('pinApp',{{id:'{id}',on:{str(on).lower()}}});0"); return wait(lambda: (id in pins()) == on, 4)
def open_page():
    if page() != "windows": ipc("windows"); wait(lambda: page() == "windows"); time.sleep(.8)
def choose(n): open_page(); js(f"document.querySelectorAll('.windowApps button')[{n}].click();0"); time.sleep(.2)
def shown(): return js("""(()=>{const b=[...root.querySelectorAll('.windowApps button')],on=b.filter(x=>x.classList.contains('picked'));return [on.map(x=>b.indexOf(x)),b.filter(x=>x.getAttribute('aria-pressed')==='true').map(x=>b.indexOf(x)),root.querySelectorAll('.windowRow').length,on[0]?.title,!!root.querySelector('[data-action=launch]')]})()""")
def stays(name, n, count, says): want = [[n], [n], count, "Same · " + says, count == 0]; time.sleep(.5); got = shown(); check("one name: " + name, got == want, [got, want])
def went(name, want): put(OUT + "gdbus.log", ""); open_page(); fi.key(ENTER); check("one name: " + name, wait(lambda: f"krunner1.Run {want}" in asked(), 4) and asked().count("krunner1.Run") == 1, asked())
def ran(): return open(OUT + "started.log").read().split() if os.path.exists(OUT + "started.log") else []
A, B = (("org.demo.Same" + n, "Same" + n, "shared-icon") for n in "AB")
put(OUT + "started.log", ""); open_page(); check("both pins are added", pin("org.demo.SameA", True) and pin("org.demo.SameB", True)); windows(A, B); wait(lambda: len(tiles()) == 6, 4)
choose(5); stays("the second of two open ones is chosen", 5, 1, "1 window"); windows(A, B, ONE); stays("it stays when another app opens a window", 5, 1, "1 window"); went("Return goes to its window", "0_{w1}")
choose(5); windows(A, B, B); stays("and when it gets a window, which makes the page higher", 5, 2, "2 windows"); js("fitMark='';refitWindows();0"); stays("and when the page is measured again", 5, 2, "2 windows")
js("send('fit',{w:600,h:400});0"); stays("and when the host changes the size", 5, 2, "2 windows"); fi.key(DOWN); time.sleep(.2); went("Return goes to its second window", "0_{w2}")
choose(5); windows(A, active=0); stays("its last window closes, the first stays open", 5, 0, "no open window"); windows(A, A); stays("the first gets a window", 5, 0, "no open window"); shot("05-one-name", (460, 0, 1460, 500)); fi.key(ENTER); check("one name: Return starts the second, not the first", wait(ran, 4) and ran() == ["org.demo.SameB"], ran())
choose(5); windows(A, A, ONE); time.sleep(.5); r = rect("[data-action=launch]"); r and fi.click(*r[:2]); check("one name: so does a click", wait(lambda: len(ran()) == 2, 4) and ran()[1] == "org.demo.SameB", ran())
windows(B); choose(4); stays("the first is closed, the second open", 4, 0, "no open window"); windows(B, B); stays("the first stays chosen", 4, 0, "no open window"); choose(5); windows(B); stays("and so does the second", 5, 1, "1 window, in use")
pin("org.demo.SameA", False); time.sleep(.5); check("one name: it moves up when the first is unpinned", shown()[:3] == [[4], [4], 1], shown())
pin("org.demo.SameB", False); check("one name: the other pins are as they were", pins() == PINS, pins()); os.path.exists(OUT + "started.log") and os.remove(OUT + "started.log")
# ---- the native bar reads the same groups ----
os.killpg(shell.pid, signal.SIGTERM); wait(lambda: not procs("qs -p") and not procs("probe.py"), 8); start(); time.sleep(3); windows(ONE, THREE, TWO); ipc("windows"); time.sleep(1.5); shot("02-native", (460, 0, 1460, 500))
for x, want, name in ((888, "0_{w2}", "first pin"), (1090, "0_{w1}", "app that is not pinned")):  # Two, and Three after the line; each has one window
    put(OUT + "gdbus.log", ""); ipc("windows") if x != 888 else None; time.sleep(1); fi.click(x, 105); check(f"native: a click on the {name} goes to its window", wait(lambda: f"krunner1.Run {want}" in asked(), 4), [l for l in asked().splitlines() if "Run" in l])
# The buttons above the windows. They are at the same place for both, so the known app shows that a click there counts.
def press(x, y): ipc("windows"); time.sleep(1); fi.click(x, y); time.sleep(.8); fi.key(ESC); fi.key(ESC); time.sleep(.6)
NEW, PIN = 1148, 1233
for name, row in (("anonymous", ("", "", "mark")), ("with an unknown class", ("", "unknown", "mark"))):
    windows(row); ipc("windows"); time.sleep(1); shot("03-" + name.split()[0], (460, 0, 1460, 500)); fi.key(ESC); fi.key(ESC); time.sleep(.5); press(NEW, 182); press(PIN, 182)
    check(f"native: a window {name} can't start or pin the app of its icon", not started() and pins() == PINS, [started(), pins()])
    ipc("windows"); time.sleep(1); fi.move(1090, 105, 4); fi.button(1, 0x111); fi.button(0, 0x111); time.sleep(1); shot("04-menu-" + name.split()[0], (460, 0, 1460, 700)); fi.key(ESC); fi.click(300, 900); time.sleep(.8)
windows(THREE); press(NEW, 182); check("native: those of a known app start it", started() == ["org.demo.Three"], started()); press(PIN, 182); check("and pin it", pins() == PINS + ["org.demo.Three"], pins())
bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and ("WebPill" in l or "init.qml" in l) and "File does not exist" not in l]; check("no warnings", not bad, bad[:5]); finish()
