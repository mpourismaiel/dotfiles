#!/usr/bin/env python3
"""The Satellites bar: how it is picked, what each pill says, and that the gaps are really open.

The host alone, so every pointer move is a real one. Try SIZE=1024x600 and SCALE=1.5 too."""
import sys
from kwin import *
notch = "notch" in sys.argv;
fi = FakeInput(); fi.move(200, 500); other = desk("--full"); p = Pill(args=["notch"] if notch else [])
W, H = state()["area"]; middle = W / 2; crop = lambda h: tuple(round(v * scale) for v in (max(0, middle - 520), 0, min(W, middle + 520), h)); scale = shot().size[0] / W
clicks = lambda: [r["click"] for r in rows(OUT + "desk.log") if "click" in r]; page = lambda: state().get("page")
pages = lambda: [m["page"] for m in p.got("page")]; bars = lambda: sorted(r for r in state()["rects"] if r[1] == 0)
away = lambda: (fi.move(200, H - 60, 6), wait(lambda: page() == "idle"), time.sleep(.7))
words = lambda sel: js(f"[...document.querySelectorAll({json.dumps(sel)})].map(e=>e.innerText.trim())")
gaps = lambda r: [(a[0] + a[2], b[0]) for a, b in zip(r, r[1:])]

# ---- picking it ----
check("the bar a new home starts with is still Capsules", js("[data.openBar,data.closedBar,data.look]") == ["capsules", "capsules", "editorial"])
p.show("appearance", 1.4); shot("01-appearance", crop(640)); r = rect(".barPick button")
check("Appearance offers it on its first page", r and "Satellites" in words(".barPick button")[0], r); fi.click(*r[:2]); time.sleep(.9); shot("02-picked", crop(640))
check("one tap sets the bar and keeps the theme", js("[data.openBar,data.closedBar,data.look,data.theme]") == ["satellites", "satellites", "editorial", "own"])
check("the tile says so", js("document.querySelector('.barPick button').className") == "active"); saved = p.got("prefs")[-1]; check("the choice is kept", (saved["open"], saved["closed"], saved["look"]) == ("satellites", "satellites", "editorial"), saved)
js("root.querySelector('[data-action=browse][data-value=Bar]').click();0"); time.sleep(.7); shot("03-bar-tab", crop(640)); check("the Bar tab has it too, picked", js("root.querySelector('.bars button.active span')?.innerText") == "Satellites")
p.show("idle"); away()

# ---- at rest ----
SOON = {"kind": "meeting", "title": "Plan the garden", "date": time.strftime("%Y-%m-%d", time.localtime(NOW + 480)), "time": time.strftime("%H:%M", time.localtime(time.time() + 480)), "endTime": "23:59"}
FULL = {"entries": DATA["entries"] + [SOON], "later": [{"id": "9", "app": "Mail", "title": "Saved", "text": "", "at": NOW}], "alertIcons": {"Chat": "utilities-terminal", "Mail": "system-file-manager"}}
quiet = bars(); check("with little to say there are two pills", len(quiet) == 2 and words(".sat") [1:] == ["2"], [quiet, words(".sat")])
p.send(set={**FULL, "onAir": {"camera": True, "sharing": True}, "live": "Camera on"}); time.sleep(.6); rest = bars(); shot("04-rest", crop(90))
check("meeting, time, notices and what is live are pills of their own", len(rest) == 4 and words(".sat")[0].endswith("m") and "2" in words(".sat")[2] and "1" in words(".sat")[2] and js("document.querySelectorAll('.sat.live svg').length") == 2, [rest, words(".sat")])
check("they hang from the edge, 24 high, with 4 between", all(r[1] == 0 and r[3] == 24 for r in rest) and all(3 <= b - a <= 5 or notch and b - a > 150 for a, b in gaps(rest)), rest)
check("every look keeps their size and colour", js("""(()=>{const was=document.documentElement.dataset.theme,bad=[];const c=()=>[...document.querySelectorAll('.sat')].map(e=>{const s=getComputedStyle(e);return [s.backgroundColor,s.color,s.fontSize,s.clipPath,s.textTransform,s.height].join()}).join('|');
  const one=c();for(const l of Object.keys(looks)){document.documentElement.dataset.theme=l;if(c()!==one)bad.push(l)}document.documentElement.dataset.theme=was;return bad})()""") == [])
a, b = gaps(rest)[0]; n = len(clicks()); fi.move((a + b) / 2, 300); fi.move((a + b) / 2, 12); fi.button(1); fi.button(0); time.sleep(.3)
check("a click between two pills reaches the app", len(clicks()) == n + 1 and page() == "idle", [clicks()[-2:], page()]); fi.move(200, H - 60); time.sleep(.4)

# ---- open ----
clock_at = rect(".sat.clock"); fi.move(clock_at[0], 12, 6); check("hover opens it", wait(lambda: page() == "home")); time.sleep(.5); full = bars(); shot("05-open", crop(120)); at = len(pages())
check("three pills, paper, dark and paper", len(full) == 3 and js("[...document.querySelectorAll('.sats')].map(e=>getComputedStyle(e).backgroundColor)") == ["rgb(251, 251, 250)", "rgb(23, 25, 29)", "rgb(251, 251, 250)"], full)
check("they fit on the screen", full[0][0] >= 0 and full[-1][0] + full[-1][2] <= W and js("[...document.querySelectorAll('.sats button')].every(b=>b.scrollWidth<=b.clientWidth+1)"), full)
check("each app that wrote shows its picture", js("(()=>{const i=[...document.querySelectorAll('.who img')],w=[...document.querySelectorAll('.sats [data-value=inbox]>span')].at(-1);return i.length===2&&(!w.offsetWidth||i.every(x=>x.getBoundingClientRect().right<w.getBoundingClientRect().left))})()"))
keys = js("[...document.querySelectorAll('.sats button')].map(b=>{const r=b.getBoundingClientRect();return r.left+r.width/2})")
for x in keys + keys[::-1]: fi.move(x, 28, 5, .012); time.sleep(.05)
check("moving over every key and gap never closes it", page() == "home" and len(pages()) == at, pages()[at:])
a, b = gaps(full)[-1]; n = len(clicks()); fi.move((a + b) / 2, 28, 4); time.sleep(.06); fi.button(1); fi.button(0); time.sleep(.2); check("a click in an open gap reaches the app", len(clicks()) == n + 1, clicks()[-2:]); away()
# A pointer at rest that lies where a gap comes: open, and it stays. Not open, closed, open.
under = [x for x in [(a + b) / 2 for a, b in gaps(full)] if any(r[0] < x < r[0] + r[2] for r in rest)]
for x in under or []:
    fi.move(x, 200); fi.move(x, 10, 3); at = len(pages()); wait(lambda: page() == "home"); time.sleep(1.8)
    check("a pointer that lies still where a gap opens keeps it open", page() == "home" and len(pages()) - at <= 1, pages()[at:]); away()
if not under: print("NOTE no gap opens under a pill on this screen")
fi.move(clock_at[0], 12, 6); wait(lambda: page() == "home"); time.sleep(.4); x = rect(".sats [data-value=tray]")[0]; fi.move(x, 30, 8); fi.move(x, 0, 3); fi.button(1); fi.button(0)
check("the very edge of the screen still hits a key", wait(lambda: page() == "tray")); time.sleep(.8); shot("06-tray", crop(620)); check("its page takes the pointer too", any(r[1] >= 50 and r[3] > 200 for r in state()["rects"]), state()["rects"])
tray = [r for r in state()["rects"] if r[1] >= 50][0]; fi.move(x, tray[1] + 80, 12, .02); time.sleep(.6); check("the pointer can travel down into the page", page() == "tray")
fi.key(ESC); check("Escape closes all of it", wait(lambda: page() == "idle")); away()

# ---- pinned, private, focus ----
fi.move(clock_at[0], 12, 6); wait(lambda: page() == "home"); time.sleep(.4); fi.click(rect(".pin")[0], 29); fi.move(200, H - 60, 6); time.sleep(1); check("pinned it stays", page() == "home"); shot("07-pinned", crop(120)); a, b = gaps(bars())[-1]; n = len(clicks()); fi.click((a + b) / 2, 30); time.sleep(.2); check("and its gaps stay open", len(clicks()) == n + 1)
fi.click(rect(".pin")[0], 29); time.sleep(.2); check("unpinned it stays while the pointer is on it", page() == "home"); fi.move(200, H - 60, 6); check("and folds after that", wait(lambda: page() == "idle")); time.sleep(.6)
p.send(set={"private": True}); time.sleep(.5); check("private says the time and nothing else", len(bars()) - 1 == 2 and [w for w in words(".sat") if w][1:] == [] and js("!document.querySelector('.sat.meeting,.kept')"), words(".sat")); shot("08-private", crop(90))
p.show("home"); check("nor when it is open", not js("document.querySelector('.who')")); p.show("idle"); p.send(set={"private": False, "focus": {"kind": "quiet"}, "alerts": []}); time.sleep(.5); check("a moon while Focus is on", js("!!document.querySelector('.sat.news [data-i=Focus]')"))
fi.move(clock_at[0], 12); fi.button(1, 0x111); fi.button(0, 0x111); check("a right-click opens the agenda", wait(lambda: page() == "agenda")); p.show("idle"); away()

# ---- with other bars ----
js("send('openBar','capsules');0"); time.sleep(.4); check("it mixes with another open bar", js("[data.openBar,data.closedBar]") == ["capsules", "satellites"] and js("!!document.querySelector('#dock .sat')")); p.show("home"); check("which opens as usual", js("!!document.querySelector('#dock .capsule')") and len(bars()) == 1, bars()); p.show("idle")
js("send('layout','satellites');0"); time.sleep(.3); js("send('look','racer');0"); time.sleep(.5); js("send('look','orbit');0"); time.sleep(.5); check("an object theme gives it back", js("[data.openBar,data.closedBar]") == ["satellites", "satellites"])
check("nothing unexpected on stderr", "Traceback" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
