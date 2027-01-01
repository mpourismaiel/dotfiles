#!/usr/bin/env python3
"""How the bar and its pages move: no blink, no jump back, no wide leftover, and nothing at all with less motion.

The page notes on every frame how visible the bar and the page are. "film" also saves pictures of one round."""
import sys
from kwin import *
fi = FakeInput(); fi.move(200, 900); other = desk("--full"); p = Pill(); W = state()["area"][0]; page = lambda: state().get("page")
clicks = lambda: [r["click"] for r in rows(OUT + "desk.log") if "click" in r]
# How much of an element shows, with everything around it. A copy that fades counts as well.
# WebKit 2.54 sometimes reads out the first value of an animation in its last frame. The screen
# never shows that: 8000 pictures of 11000 fades had none. A touched style is worked out again,
# so a real blink still counts.
js("""window.seen=e=>{let v=1;for(let n=e;n&&n.nodeType===1;n=n.parentElement){const s=getComputedStyle(n);if(s.display==='none'||s.visibility==='hidden')return 0;if(s.opacity<1)n.style.setProperty('--again',performance.now());v*=+getComputedStyle(n).opacity}return v};
window.most=(q,k)=>1-[...document.querySelectorAll(q)].reduce((v,e)=>v*(1-Math.min(...[e,...e.querySelectorAll(k)].map(seen))),1);window.film=[];window.rolling=false;
window.roll=()=>{film=[];rolling=true;const f=()=>{if(!rolling)return;film.push([performance.now(),most('#dock','.wing button'),most('main:not(.idle,.home)','header'),data.page,document.querySelectorAll('.leaving').length]);requestAnimationFrame(f)};f()};0""")
def film(act, after=.6): js("roll();0"); act(); time.sleep(after); return js("(rolling=false,film)")
low = lambda f, i: round(min(r[i] for r in f), 2)
def calm(name):
    ok = wait(lambda: not js("document.querySelectorAll('.leaving').length+document.getAnimations().filter(a=>a.id==='bar'||a.id==='resize').length"), 2); check(name, ok, js("document.querySelectorAll('.leaving').length"))
# The parts of the bar that take the pointer now. Satellites has real gaps between them, and the
# clock's digits move those: at 17:47 the middle of the screen is one. Line is only 5 high. So aim at a
# part, never at a fixed place.
parts = lambda: sorted(r for r in state()["rects"] if r[1] == 0)
middle = lambda: min(((r[0] + r[2] / 2, min(10, r[3] // 2)) for r in parts()), key=lambda at: abs(at[0] - W / 2))
inside = lambda x, r: any(a[0] + 1 < x < a[0] + a[2] - 1 for a in r)
def gap(): a, b = (parts() * 2)[:2]; return (a[0] + a[2] + b[0]) / 2  # the first one; without any, the middle of the bar, and then the checks fail
def point(x, y): fi.move(x - 8, y); fi.move(x, y, 2)  # two moves, as a hand makes them
def hover(on): point(*middle() if on else (fi.x, 500))
opened = lambda f: any(r[3] == "home" for r in f)

for bar in ("satellites", "capsules", "island", "beads", "line", "side"):
    js(f"send('layout','{bar}');0"); time.sleep(.5)
    f = film(lambda: hover(True)); g = film(lambda: hover(False), 1); check(f"{bar}: opening and folding never leaves the top empty", opened(f) and page() == "idle" and low(f, 1) >= .3 and low(g, 1) >= .3, [opened(f), low(f, 1), low(g, 1), len(f)])
js("send('layout','satellites');0"); time.sleep(.5)

# ---- pages ----
p.show("home"); f = film(lambda: p.send(show="tray")); check("a page opens below without the bar blinking", low(f, 1) > .99, low(f, 1))
check("the page comes in, and never goes back", all(b[2] >= a[2] - .02 for a, b in zip(f, f[1:])) and f[-1][2] > .99)
f = film(lambda: p.send(show="clock")); check("from page to page neither the bar nor the page goes away", low(f, 1) > .99 and js("data.page") == "clock", [low(f, 1), low(f, 2)])
card = js("film.map(()=>0)") and film(lambda: p.send(show="calendar")); check("the card itself stays", js("getComputedStyle(root).opacity") == "1" and low(card, 1) > .99)
f = film(lambda: p.send(show="idle")); steps = [r[2] for r in f if r[3] == "idle"]; check("a page fades out instead of vanishing", any(.05 < v < .95 for v in steps) and steps[-1] == 0, [round(v, 2) for v in steps[:12]]); calm("and nothing of it is left")
p.show("agenda"); n = js("root.getAnimations({subtree:true}).length"); p.send(set={"volume": 47}); time.sleep(.12); check("news about something else does not move an open page", js("root.getAnimations({subtree:true}).length") == n)
button = js("(()=>{window.held=document.querySelector('#dock [data-value=tray]');held.focus();return document.activeElement===held})()"); p.send(set={"alerts": DATA["alerts"][:1]}); time.sleep(.3)
check("a key keeps its place and the keyboard when a count changes", button and js("document.activeElement===held&&held.isConnected&&/1/.test(document.querySelector('#dock [data-value=inbox]').innerText)")); p.show("idle")

# ---- turning back halfway ----
js("roll();0")
for i, pause in enumerate((.16, .2, .24, .3, .14, .36, .18, .44, .15, .22, .33, .17)): hover(True); time.sleep(pause); hover(False); time.sleep(pause * .8)
f = js("(rolling=false,film)"); jump = max(abs(b[1] - a[1]) for a, b in zip(f, f[1:]) if b[0] - a[0] < 40); check("twelve quick turns: the bar is always there", opened(f) and low(f, 1) >= .3, [opened(f), low(f, 1)]); check("and changes step by step", jump < .55, round(jump, 2))
check("it ends folded", wait(lambda: page() == "idle")); calm("with nothing left behind")
# The same at a few times of day: the narrowest and the widest clock, and two that put a gap in the middle of the screen.
js("window.real=Date.prototype.toTimeString;0"); pages = lambda: [m["page"] for m in p.got("page")]
def leave_and_return(where):
    """Open the bar, leave it, and come back to where() before it folds. Says what the pages did since, and whether it was about to fold."""
    rest = parts(); hover(True); wait(lambda: page() == "home" and parts() != rest); x, n = where(), len(pages()); point(fi.x, 500); time.sleep(.2); left = "hover" in state()["timers"]
    point(x, 10) if inside(x, parts()) else fi.move(x, 10); time.sleep(.6); return pages()[n:], left, x, parts()
for at in ("11:11", "11:12", "17:47", "22:24"):
    js(f"Date.prototype.toTimeString=()=>'{at}:00';update(data);0"); time.sleep(.3); rest, x = parts(), gap()
    n, c = len(pages()), len(clicks()); fi.move(x, 10); time.sleep(.6); fi.button(1); fi.button(0); time.sleep(.2); check(f"{at}: the gap at rest is not the bar, and a click there lands in the app", pages()[n:] == [] and len(clicks()) == c + 1, [x, rest, pages()[n:]]); fi.move(x, 500); wait(lambda: page() == "idle")
    did, left, x, r = leave_and_return(lambda: middle()[0]); check(f"{at}: coming back in time keeps it open", page() == "home" and left and did == [] and inside(x, r), [did, left, x, r])
    hover(False); check("and leaving for good folds it", wait(lambda: page() == "idle")); time.sleep(.6)
    did, left, x, r = leave_and_return(gap); check("coming back to an open gap does not", did == ["idle"] and left, [did, left, x, r]); fi.move(x, 500); time.sleep(.6)
js("Date.prototype.toTimeString=real;update(data);0"); time.sleep(.3)

# ---- many fast page changes, then a click beside the bar ----
for bar in ("satellites", "capsules"):
    js(f"send('layout','{bar}');0"); time.sleep(.5); order = ["tray", "clock", "calendar", "launcher", "idle", "inbox", "appearance", "menu", "windows"]
    for i in range(36): p.send(show=order[i % len(order)]); time.sleep((.02, .05, .09, .16)[i % 4])
    p.send(show="idle"); wait(lambda: page() == "idle"); time.sleep(.1); r = state()["rects"]  # At once: the script may still be behind.
    check(f"{bar}: after 36 fast changes only the bar takes the pointer", all(b[1] == 0 and b[3] <= 36 and W / 2 - 200 <= b[0] and b[0] + b[2] <= W / 2 + 200 for b in r), r)
    n = len(clicks()); wide = [(W / 2 - 300, 20), (W / 2 + 300, 20), (W / 2, 70), (W / 2 - 200, 200), (W / 2 + 200, 400)]
    for x, y in wide: fi.move(x, y); fi.button(1); fi.button(0); time.sleep(.04)
    time.sleep(.2); check("and clicks around it land in the app", len(clicks()) == n + len(wide) and page() == "idle", clicks()[n:]); check("the bar's own places follow", wait(lambda: 0 < sum(b[2] for b in state()["sent"]) < 320 and all(b[1] == 0 for b in state()["sent"]), 8), state()["sent"]); calm("nothing is left on screen")

# The script of a page can be busy for a while, as when Appearance draws its pictures. The window must not wait for it.
p.show("calendar"); js("setTimeout(()=>{const e=performance.now()+1500;while(performance.now()<e);},0);0"); p.send(show="idle"); time.sleep(.5); late = clicks(); fi.click(W / 2 - 300, 300); time.sleep(.2)
check("a closed page takes no click, even while its script is busy", len(clicks()) == len(late) + 1, clicks()[len(late):]); time.sleep(1.5); calm("and it folds after that")

# ---- who opened it ----
js("send('layout','satellites');0"); time.sleep(.4); hover(True); wait(lambda: page() == "home"); time.sleep(.4); x = rect("#dock [data-value=tray]")[0]
fi.click(x, 28); wait(lambda: page() == "tray"); time.sleep(.4); fi.click(x, 28); check("the same key folds its page", wait(lambda: page() == "home")); hover(False); check("and the bar folds when the pointer goes", wait(lambda: page() == "idle")); time.sleep(.6)
hover(True); time.sleep(.03); fi.button(1); fi.button(0); wait(lambda: page() == "home"); hover(False); time.sleep(.9); check("a bar opened with a click stays", page() == "home"); fi.click(300, 900); check("until a click elsewhere", wait(lambda: page() == "idle")); time.sleep(.6)
hover(True); wait(lambda: page() == "home"); time.sleep(.3); fi.click(rect("#dock [data-value=tray]")[0], 28); wait(lambda: page() == "tray"); time.sleep(.3); fi.key(ESC); check("Escape under a pointer that lies still stays closed", wait(lambda: page() == "idle") and (time.sleep(.9), page() == "idle")[1]); hover(False); time.sleep(.5)

# ---- pictures of one round ----
if "film" in sys.argv:
    p.send(set={"later": DATA["alerts"][:1]}); time.sleep(.3); hover(True); wide = (460, 0, 1460, 560); go = [None, lambda: p.send(show="tray"), lambda: p.send(show="clock"), lambda: p.send(show="idle")]
    os.makedirs(OUT + "film", exist_ok=True); n = 0
    for act in go:
        act and act(); end = time.time() + 1
        if act is go[-1]: hover(False)
        while time.time() < end: t = time.time(); shot(None, wide).save(OUT + f"film/{n:03}.png", compress_level=1); n += 1; time.sleep(max(0, .033 - time.time() + t))

# ---- less motion ----
p.send(still=True); p.show("home"); check("the setting reaches the page", wait(lambda: js("reduced.matches"))); f = film(lambda: p.send(show="tray"), .4) + film(lambda: p.send(show="clock"), .4) + film(lambda: p.send(show="idle"), .4)
check("with less motion nothing fades and nothing is copied", all(r[1] in (0, 1) and r[2] in (0, 1) and not r[4] for r in f) and low(f, 1) == 1, [low(f, 1), max(r[4] for r in f)])
n = len(pages())
for i in range(8): hover(True); time.sleep(.2); hover(False); time.sleep(.15)
check("and quick turns end folded", wait(lambda: page() == "idle") and "home" in pages()[n:], pages()[n:]); p.send(still=False); check("it can be turned off again", wait(lambda: not js("reduced.matches")))
check("nothing unexpected on stderr", "Traceback" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
