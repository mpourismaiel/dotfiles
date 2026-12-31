#!/usr/bin/env python3
"""The native launcher alone: quick, ordinary changes to favorites and pins stay, on screen,
in launcher.json and after a new start. Needs nothing of the web pill.

The copy in the empty home gets a line of log in both toggles, and two IPC calls to look at
the settings and to change pins in one go. What must be saved is worked out from that log."""
import glob, re, sys
from shell import *
SHARE = "/tmp/share"; os.makedirs(SHARE)
for name in os.listdir("/usr/share"):
    if name != "applications": os.symlink("/usr/share/" + name, SHARE + "/" + name)
for i in range(15): put(f"{SHARE}/applications/app{i:02}.desktop", f"[Desktop Entry]\nType=Application\nName=App {i:02}\nExec=/bin/true\nIcon=utilities-terminal\n")
os.environ["XDG_DATA_DIRS"] = SHARE
def patch(file, old, new): s = open(PILL + file).read(); assert s.count(old) == 1, old; put(PILL + file, s.replace(old, new))
patch("/Launcher.qml", "function toggleFav(a) {", 'function toggleFav(a) { console.info("TOGGLE favorites " + a.id);')
patch("/Launcher.qml", "function togglePin(a) {", 'function togglePin(a) { console.info("TOGGLE pinned " + a.id);')
patch("/init.qml", "        function voicePolishToggle(): void {", '''        function testState(): string { return JSON.stringify([settings.favorites, settings.pinned, root.appGroups.filter(g => g.pinned).map(g => g.appId)]); }
        function testPins(): void { for (const a of root.appList) { console.info("TOGGLE pinned " + a.id); root.togglePin(a); } }
        function voicePolishToggle(): void {''')
fi = FakeInput(); fi.move(300, 900); other = desk("--plain")
def quit(p): os.killpg(p.pid, signal.SIGTERM); wait(lambda: not procs("qs -p"), 8); time.sleep(.3)
def up(): p = start(); time.sleep(3); return p
def due():
    """Both lists, from every change that the pill was asked for."""
    out = {"favorites": [], "pinned": []}
    for what, id in re.findall(r"TOGGLE (\w+) (\w+)", open(OUT + "qs.log").read()): out[what].remove(id) if id in out[what] else out[what].append(id)
    return [out["favorites"], out["pinned"]]
def disk():
    try: now = json.load(open(path)); return [now["favorites"], now["pinned"]]
    except ValueError: return None  # Half written.
shown = lambda: json.loads(ipc("testState").stdout)
def settled(name, bad):
    ok = wait(lambda: shown()[:2] == due() == disk(), 1.5)
    if not ok: bad.append((name, {"asked": due(), "screen": shown()[:2], "file": disk()})); again()
    return ok
def again():
    """After a loss, start the count from what is there."""
    now = shown(); open(OUT + "qs.log", "w").write("".join(f"TOGGLE {w} {id}\n" for w, ids in zip(("favorites", "pinned"), now) for id in ids))
p = up(); path = glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True)[0]
quit(p); open(OUT + "qs.log", "w").close(); p = up(); ipc("launcher"); time.sleep(1); fi.key(TAB); time.sleep(.6); shot("all", (460, 0, 1460, 560))
spots = [(722 + 119 * (i % 5), 248 + 86 * (i // 5)) for i in range(15)]
def star(x, y, pause): fi.move(x + 40, y - 22); time.sleep(pause / 2); fi.button(1); fi.button(0); time.sleep(pause / 2)
asked = lambda: len(re.findall("TOGGLE", open(OUT + "qs.log").read()))
for name, pause, rounds in (("a click on each star, 8 a second", .12, 6), ("a click on each star, 40 a second", .025, 20)):
    bad, before = [], asked()
    for n in range(rounds):
        for s in spots: star(*s, pause)
        settled(f"round {n + 1}", bad)
    check(f"favorites: {name}, {rounds} rounds", not bad, f"{len(bad)} rounds lost a change; first: {bad[0]}" if bad else f"{asked() - before} changes"); bad or check("each click counted", asked() - before == rounds * len(spots), asked() - before); shot("stars", (460, 0, 1460, 560))
bad, before = [], asked()
for n in range(6):
    for x, y in spots[:9]: fi.move(x, y); fi.button(1, 0x111); fi.button(0, 0x111); time.sleep(.05); fi.click(x + 60, y + 81)
    settled(f"round {n + 1}", bad)
check("pins: the menu of 9 apps, one after the other, 6 rounds", not bad, f"{len(bad)} rounds lost a change; first: {bad[0]}" if bad else f"{asked() - before} changes"); bad or check("each click counted", asked() - before == 54, asked() - before)
bad = []
for n in range(21): ipc("testPins"); settled(f"round {n + 1}", bad)
check("pins: 15 changes in one go, 21 rounds", not bad, f"{len(bad)} rounds lost a change; first: {bad[0]}" if bad else "")
for s in spots[:7]: star(*s, .025)
time.sleep(1); want = due(); quit(p); check("the file has what was asked for", disk() == want, {"asked": want, "file": disk()}); p = up(); now = shown(); check("and so has the screen after a new start", now == [*want, want[1]], {"asked": want, "screen": now}); ipc("launcher"); time.sleep(1); shot("restart", (460, 0, 1460, 560)); quit(p); finish()
