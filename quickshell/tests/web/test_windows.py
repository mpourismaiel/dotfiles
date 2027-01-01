#!/usr/bin/env python3
"""The Windows page follows what is on it, and each app says whether it has a window.

The host alone with made-up apps. Add "satellites", "notch" or the name of a bar. Try SIZE=1024x600 and SCALE=1.5 too."""
import sys
from kwin import *
args = sys.argv[1:]; notch = "notch" in args; bar = next((a for a in args if a not in ("notch", "looks")), "capsules")
fi = FakeInput(); fi.move(200, 500); other = desk("--full"); p = Pill(args=["notch"] if notch else []); W, H = state()["area"]; scale = shot().size[0] / W
COLORS = ["#d9644a", "#8a62b8", "#4b5563", "#3f7fb5", "#14706b", "#5b9a5e", "#34548a", "#3f7fb5", "#c79a3a", "#b5557f"]
os.makedirs("/tmp/icons", exist_ok=True)
for i, c in enumerate(COLORS): open(f"/tmp/icons/{i}.svg", "w").write(f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect x="4" y="4" width="56" height="56" rx="15" fill="{c}"/><circle cx="32" cy="32" r="{9 + i % 4 * 3}" fill="#fff" fill-opacity=".85"/></svg>')
NAMES = ["Fox", "Editor", "Terminal", "Raven", "Board", "Slate", "Wave", "Crow", "Atlas", "Dune"]
def world(pins, extras=0, desks=6, wins=(), active=None):
    """wins: (app number, title, desktop, minimized)."""
    name = lambda i: NAMES[i % 10] + ("" if i < 10 else f" {i // 10 + 1}"); icon = lambda i: f"/tmp/icons/{i % 10}.svg"
    return {"apps": [name(i) for i in range(pins)], "icons": [icon(i) for i in range(pins)], "running": [0] * pins, "extras": [{"name": name(i), "icon": icon(i), "key": "win:" + name(i)} for i in range(pins, pins + extras)],
            "desktops": [{"id": i + 1, "regular": True} for i in range(desks)], "spaces": list(range(1, desks + 1)), "focused": 1,
            "windows": [{"id": 100 + i, "app": a, "title": t, "desktop": f"Desktop {d}", "spaces": [d], "minimized": m, "restore": False, "active": i == active} for i, (a, t, d, m) in enumerate(wins)]}
OWNER = world(7, 1, 6, [(1, "Front page", 1, False), (2, "notes.txt", 1, False), (5, "project//assistant — dashboard", 2, False), (8, "Chats", 3, False)], 0)
LONG = "A very long title that goes on and on about one single page, and then says the name of the app at the end — Fox"
size = lambda: js("[root.offsetWidth,root.offsetHeight]"); page = lambda: state().get("page"); clicks = lambda: [r["click"] for r in rows(OUT + "desk.log") if "click" in r]
def put(w, group=1, pause=.35): p.send(set=w); time.sleep(.2); js(f"document.querySelector('.windowApps button[data-value=\"{group}\"]')?.click();0"); time.sleep(pause)
def picture(name): h = min(H, 740); shot(name, tuple(round(v * scale) for v in (max(0, W / 2 - 520), 0, min(W, W / 2 + 520), h)))
# The room under the last thing on the page, what is cut off, and whether all of it can be reached.
def facts(): return js("""(()=>{const s=root.querySelector('section'),r=root.getBoundingClientRect(),last=[...s.querySelectorAll('button,p,h4,h2')].map(e=>e.getBoundingClientRect()).reduce((a,b)=>b.bottom>a?b.bottom:a,0),stage=document.documentElement.classList.contains('staged')?stageHeight:0;
  const wide=[...s.querySelectorAll('button')].filter(b=>{const q=b.getBoundingClientRect();return q.left<r.left||q.right>r.right}).length;
  return {spare:Math.round(r.bottom-stage-last),scrolls:s.scrollHeight>s.clientHeight+1,sideways:s.scrollWidth>s.clientWidth+1,wide,left:r.left,right:innerWidth-r.right,top:r.top,bottom:r.bottom,high:innerHeight}})()""")
def snug(name):
    f = facts(); check(name, f["spare"] <= 40 and f["spare"] >= 4 and (not f["scrolls"] or size()[1] == room()[1]) and not f["sideways"] and not f["wide"] and abs(f["left"] - f["right"]) <= 1, [size(), f]); return size()
js(f"send('layout','{bar}');0"); time.sleep(.6); p.send(set=OWNER); p.show("windows", 1.1)
room = lambda: js("[data.room.w,data.room.h]")

# ---- the arrangement this was made for ----
put(OWNER, 5); picture("01-owner"); before = snug("six desktops, eight apps and one window: no empty area"); check("it is much smaller than before", before[0] * before[1] < 890 * 630 * .45 or W < 900, before)
dock = js("(()=>{const r=dock.getBoundingClientRect();return [r.left,r.width]})()"); strip = rect(".windowApps button")
marks = lambda: js("[...document.querySelectorAll('.windowApps button')].map(b=>(b.querySelector('.mark')?.className||''))"); O, A = "mark", "mark active"
check("each open app has a mark, the one in use its own, and closed ones none", marks() == [A, O, "", "", O, "", "", O], marks())
check("the words say so too", js("[...document.querySelectorAll('.windowApps button')].map(b=>b.ariaLabel)")[:3] == ["Fox · 1 window, in use", "Editor · 1 window", "Terminal · no open window"] and js("[...document.querySelectorAll('.windowApps button')].map(b=>b.ariaPressed)").index("true") == 4)
check("what is looked at has no mark of its own", js("(()=>{const c=b=>getComputedStyle(b),a=document.querySelector('.windowApps .picked'),b=document.querySelector('.windowApps button:not(.picked)');return c(a).backgroundColor!==c(b).backgroundColor||c(a).boxShadow!==c(b).boxShadow})()"))
js("document.querySelector('.windowApps [data-value=\"3\"]').click();0"); time.sleep(.3); picture("02-closed-pin"); closed = snug("a closed app is as small"); check("looking at it does not mark it open", marks()[2] == "" and "Launch Terminal" in js("root.innerText"))
check("another app changes neither the width nor the place of the bar and the apps", closed[0] == before[0] and js("(()=>{const r=dock.getBoundingClientRect();return [r.left,r.width]})()") == dock and rect(".windowApps button") == strip, [before, closed])

# ---- clicks beside and below ----
js("document.querySelector('.windowApps [data-value=\"5\"]').click();0"); time.sleep(.3); r = js("[root.offsetLeft,root.offsetTop,root.offsetWidth,root.offsetHeight]")
check("only the smaller page takes the pointer", wait(lambda: [q for q in state()["rects"] if q[1] > 20] == [r] or bar in ("island", "line", "fan", "original") and r in state()["rects"]), [state()["rects"], r])
for x, y in ((W / 2, r[1] + r[3] + 14), (r[0] - 14, r[1] + 100)):
    if y >= H or x < 0: continue
    n = len(clicks()); p.show("windows", .6); fi.click(x, y); check("a click just outside reaches the app below", wait(lambda: len(clicks()) == n + 1) and wait(lambda: page() == "idle"), clicks()[-2:])
p.show("windows", 1); check("the host knows where the page ends", p.got("page")[-1]["bottom"] == r[1] + js("root.offsetHeight"), [p.got("page")[-1], r])

# ---- actions ----
js("document.querySelector('.windowApps [data-value=\"5\"]').click();0"); time.sleep(.2); low = size(); dots = rect("[data-action=windowMenu]"); fi.click(*dots[:2]); time.sleep(.4); picture("03-actions"); high = snug("the actions make it taller"); check("and not wider", high[0] == low[0] and high[1] > low[1] and rect("[data-action=windowMenu]") == dots, [low, high])
n = len(p.got("action")); r = rect(".winActions [data-action=moveWindow]"); fi.click(*r[:2]); check("one of them works", wait(lambda: p.got("action", action="windowAction", value={"id": 102, "verb": "move", "destination": 1})), p.got("action")[n:]); time.sleep(.3); check("and it is small again", size() == low, size())

# ---- few, many, none ----
put(world(1, 0, 1, [(1, "Front page", 1, False)], 0)); picture("04-one"); one = snug("one app and one window"); check("has a smallest size", one[0] >= 480 or W < 500, one)
put(world(2, 0, 2)); picture("05-nothing-open"); snug("nothing open")
put(world(0, 0, 2)); picture("06-empty"); snug("no apps at all"); check("says so", "No open windows" in js("root.innerText") and "Launch" not in js("root.innerText"), js("root.innerText"))
put(world(4, 1, 4, [(1, LONG, 1, False), (1, "Second", 2, True), (5, "x", 1, False)], 0)); picture("07-long-title"); check("a long title is cut, and does not set the width", snug("a long title")[0] < 700 and js("(()=>{const e=root.querySelector('.windowRow span');return e.scrollWidth>e.clientWidth})()"), size())
MANY = world(12, 9, 14, [(1, f"Page {i}", i % 14 + 1, i % 5 == 0) for i in range(30)] + [(a, "Window", 1, False) for a in range(2, 22, 2)], 0); put(MANY); picture("08-many"); f = facts(); top = room()
check("many: no larger than the room, and it scrolls", f["scrolls"] and not f["sideways"] and not f["wide"] and size() == top and f["bottom"] <= H, [f, top])
check("every app can be reached", js("[...document.querySelectorAll('.windowApps button')].every(b=>{const r=b.getBoundingClientRect(),q=root.getBoundingClientRect();return r.left>=q.left&&r.right<=q.right})"))
fi.move(W / 2, 400); [fi.scroll(120) for _ in range(40)]; time.sleep(.6); check("and the last window with the wheel", js("(()=>{const r=[...root.querySelectorAll('.windowRow')].at(-1).getBoundingClientRect();return r.bottom<=root.getBoundingClientRect().bottom})()")); picture("09-many-end")
js("document.querySelector('.windowApps [data-value=\"2\"]').click();0"); time.sleep(.3); check("another app starts at the top", js("root.querySelector('section').scrollTop") == 0)
for _ in range(20): fi.key(RIGHT)
time.sleep(.3); check("the keys reach the last app, in view", js("(()=>{const e=root.querySelector('.windowApps .picked'),r=e.getBoundingClientRect(),q=root.querySelector('section').getBoundingClientRect();return e.dataset.value==='21'&&r.top>=q.top-1&&r.bottom<=q.bottom+1})()"))

# ---- changes while it is open ----
put(OWNER, 1); a = size(); more = json.loads(json.dumps(OWNER)); more["windows"] += [{**more["windows"][0], "id": 200 + i, "title": f"Page {i}", "active": False} for i in range(3)]; put(more, 1); b = snug("three more windows"); check("make it taller", b[1] > a[1] and b[0] == a[0], [a, b]); check("the count shows", js("root.querySelector('.windowApps sup').textContent") == "4"); picture("10-four-windows"); put(OWNER, 1); check("and it goes back", size() == a, [a, size()])
js("window.sizes=[];new ResizeObserver(()=>sizes.push([root.offsetWidth,root.offsetHeight])).observe(root);0"); time.sleep(.2); js("sizes.length=0;0")
for i in range(6): p.send(set={"volume": 40 + i}); time.sleep(.08)
time.sleep(.3); check("news about something else does not resize it", js("sizes.length") == 0, js("sizes")); said = js("fitMark"); put(OWNER, 2); time.sleep(.3); n = js("sizes.length"); check("one choice resizes it at most once", n <= 1, js("sizes"))
strip = rect('.windowApps button[data-value="8"]'); fi.move(*strip[:2], 4); time.sleep(.7); check("pointing at an app shows its windows", "Chats" in js("root.innerText")); check("and the app stays under the pointer", rect('.windowApps button[data-value="8"]') == strip)
fi.key(LEFT); fi.key(LEFT); fi.key(LEFT); time.sleep(.3); check("arrows walk the apps", js("root.querySelector('.windowApps .picked').dataset.value") == "5"); fi.key(KEYS["1"]); check("a number picks a window", wait(lambda: p.got("action", action="window", value=102)))
# Two pins with one name: by the key of the host, or in their order when a host sends none.
twins = world(4, 0, 2, [(2, "First", 1, False), (3, "Second", 1, False)], 0); twins["apps"][1] = twins["apps"][2] = "Same"; keys = ["pin:a", "pin:b", "pin:c", "pin:d"]; on = lambda: js("[+root.querySelector('.windowApps .picked').dataset.value,root.querySelector('.windowRow span').textContent]")
for name, more in (("with keys", {"appKeys": keys}), ("without keys", {"appKeys": None}), ("with too few keys", {"appKeys": keys[:1]})):
    put({**twins, **more}, 3); got = [on()]; p.send(set={"volume": 61}); time.sleep(.3); got.append(on()); js("fitMark='';refitWindows();0"); time.sleep(.3); got.append(on()); check("two pins with one name, " + name, got == [[3, "Second"]] * 3, got)
turn = lambda l: [l[2], l[0], l[1], l[3]]
put({**twins, "appKeys": keys}, 3); p.send(set={"apps": turn(twins["apps"]), "appKeys": turn(keys), "windows": [{**w, "app": {2: 3, 3: 1}[w["app"]]} for w in twins["windows"]]}); time.sleep(.4); check("a key leads to it in another order too", on() == [1, "Second"], on()); put({**OWNER, "appKeys": None}, 5)
p.send(set={"private": True}); time.sleep(.5); picture("11-private"); f = facts(); check("private is small and names nothing", "assistant" not in js("root.innerText") and size()[1] < 330 and f["spare"] >= 4, [size(), f]); p.send(set={"private": False}); time.sleep(.4); check("and back", size()[0] == a[0])
p.show("tray"); tray = js("[root.offsetWidth,root.offsetHeight]"); check("other pages keep their size", tray[0] == 460 and tray[1] >= 400 or H < 700, tray); p.show("windows"); check("the page opens at its size", size()[0] == a[0])
p.send(still=True); wait(lambda: js("reduced.matches")); js("document.querySelector('.windowApps [data-value=\"1\"]').click();document.querySelector('.windowApps [data-value=\"3\"]').click();0"); check("with less motion nothing moves", js("document.getAnimations().filter(a=>a.id==='resize').length") == 0); p.send(still=False); time.sleep(.3)

# ---- every look ----
if "looks" in args:
    os.makedirs(OUT + "looks", exist_ok=True); bad = []
    for look in js("Object.keys(looks)"):
        js(f"send('look','{look}');0"); time.sleep(.3); js(f"send('layout','{bar}');0"); p.show("windows", .9); put(OWNER, 5, .4); f = facts(); picture("looks/" + look)
        if f["scrolls"] or f["sideways"] or f["wide"] or not 4 <= f["spare"] <= 50: bad.append([look, size(), f])
        fi.move(200, 500); put(OWNER, 1); mark = js("(()=>{const m=root.querySelector('.picked .mark.active');return [getComputedStyle(m).backgroundColor,getComputedStyle(m.parentElement).backgroundColor]})()")
        if mark[0] == mark[1]: bad.append([look, "the mark cannot be seen", mark])
    check("every look fits its contents", not bad, bad)
check("nothing unexpected on stderr", "Traceback" not in open(OUT + "host.err").read() and "Error" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
