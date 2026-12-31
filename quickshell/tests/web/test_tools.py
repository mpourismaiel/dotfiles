#!/usr/bin/env python3
"""One Tools page in the real web pill: every tile leads somewhere, and Back leads to it again.

Also the native panes behind it, which a web page opens and which must come back to that page."""
from shell import *
fi = FakeInput(); fi.move(300, 900); other = desk("--plain"); shell = start("--web")
check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(3)
MID = state()["area"][0] / 2; VIEW = (int(MID) - 560, 0, int(MID) + 560, 760); opened = lambda name: wait(lambda: page() == name, 5)
def click(sel): r = js("(()=>{const e=document.querySelector(%s);if(!e)return null;e.scrollIntoView({block:'nearest',behavior:'instant'});const r=e.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % json.dumps(sel)); r and fi.click(*r); time.sleep(.5); return bool(r)
def tile(name): return (lambda r: r and (fi.click(*r), time.sleep(.6)) and True)(js("(()=>{const b=[...document.querySelectorAll('.menuGrid button')].find(b=>b.innerText.trim()===%s);if(!b)return null;const r=b.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % json.dumps(name)))
closed = lambda: (fi.key(ESC), fi.key(ESC), opened("idle"), time.sleep(.5))
TILES = {"Calendar", "Agenda", "Finance", "Done", "Clipboard", "Weather", "Clocks", "Memos", "Devices", "Habits", "Games", "Emoji", "Capture", "Whiteboard", "Voice", "Disk", "Updates", "Status icons", "Settings", "Appearance"}

ipc("tools"); check("the tools shortcut opens Tools", opened("menu")); time.sleep(.6); shot("01-tools", VIEW); names = set(js("[...document.querySelectorAll('.menuGrid button')].map(b=>b.innerText.trim())"))
off = set(n.capitalize() for n in js("data.hide")); check("every tool is there", names == TILES - off, [sorted(TILES - off - names), sorted(names - TILES)]); check("and all of it shows without scrolling", js("(()=>{const s=root.querySelector('section');return s.scrollHeight<=s.clientHeight+1})()"))
ipc("tools"); check("the same shortcut closes it", opened("idle")); time.sleep(.5)
for name, goes in {"Calendar": "calendar", "Agenda": "agenda", "Done": "done", "Clipboard": "clipboard", "Clocks": "tools", "Memos": "tools", "Devices": "tools", "Appearance": "appearance"}.items():
    ipc("tools"); opened("menu"); time.sleep(.4); ok = tile(name) and opened(goes); title = js("root.querySelector('header').innerText")
    check(f"{name} opens, and ‹ Tools leads back", ok and "‹ Tools" in title and (goes != "tools" or name in title) and click("header [data-value=menu]") and opened("menu"), [page(), title]); closed()
check("no second list of tools beside a tool", not js("(()=>{toolAction('tool','Memos');return !!document.querySelector('.tools section>nav')})()"))
ipc("clipboard"); opened("clipboard"); time.sleep(.4); check("Memos in Clipboard still leads to Memos", click(".clipTop [data-value=Memos]") and opened("tools") and js("!!root.querySelector('#memo')")); shot("02-memos", VIEW); closed()
ipc("expand"); opened("home"); time.sleep(.4); fi.key(KEYS["t"]); check("T on the bar opens the same Tools", opened("menu")); closed()
js("send('layout','original');0"); time.sleep(.5); ipc("expand"); opened("home"); time.sleep(.6); check("so does the button on the Original bar", click("main [title=Tools]") and opened("menu")); time.sleep(.5); shot("03-original", VIEW)
check("and a tool there leads back to Tools", tile("Clocks") and opened("tools") and "‹ Tools" in js("root.querySelector('header').innerText") and click("header [data-value=menu]") and opened("menu")); closed(); js("send('layout','satellites');0"); time.sleep(.5)
ipc("launcher"); opened("launcher"); time.sleep(.5); fi.type("memo"); time.sleep(.4); check("the launcher finds a tool by name", "Memos" in text() and "Toolbox" not in text(), text()); fi.click(*js("(()=>{const r=[...document.querySelectorAll('#launchRows button')].find(b=>b.innerText.startsWith('Memos')).getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()")); check("and opens it", opened("tools") and wait(lambda: js("!!root.querySelector('#memo')"))); closed()

# ---- the native panes: Back is the first button of their header ----
BACK = {"Games": (MID - 236, 61), "Voice": (MID - 236, 61), "Updates": (MID - 406, 61), "Settings": (MID + 197, 65)}  # its arrow, or the cross that does the same
for name, at in BACK.items():
    ipc("tools"); opened("menu"); time.sleep(.4); tile(name); gone = opened("idle"); time.sleep(1); shot("04-" + name.lower(), VIEW); fi.click(*at)
    check(f"{name}: Back in the native pane leads to the same Tools", gone and opened("menu"), page()); time.sleep(.6); shot("05-back-" + name.lower(), VIEW); closed()
ipc("tools"); opened("menu"); time.sleep(.4); tile("Status icons"); opened("idle"); time.sleep(1); shot("04-status", VIEW); fi.key(ESC); fi.click(300, 900); time.sleep(.5); check("Status icons opens and closes", page() == "idle")
ipc("tray"); opened("tray"); time.sleep(.5); js("send('native','battery');0"); opened("idle"); time.sleep(1); shot("04-battery", VIEW); fi.click(MID - 208, 61); opened("tray"); check("one that the tray page opened leads back to the tray", page() == "tray", page()); closed()
js("send('native','trayIcons');0"); time.sleep(.9); ipc("launcher"); check("the launcher is the web one, over a native pane too", opened("launcher")); time.sleep(.5); shot("06-launcher", VIEW); closed()
bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and ("WebPill" in l or "init.qml" in l) and "does not exist" not in l]; check("no warnings from qs", not bad, bad[:6])
os.killpg(shell.pid, signal.SIGTERM); time.sleep(1); finish()
