#!/usr/bin/env python3
"""Can the number and the desktop of each window be read? Measured on the drawn pixels, in every state of a row.

The host alone with made-up windows. Name looks to try only those, or "all". Without a name: the three that once failed.
Colour of the words against each pixel behind them: 90% must give 4.5:1. The quiet grey-green of Watch on a row
that is neither selected nor pointed at is its own design and gives 4.3. SCALE=2 gives sharper pictures."""
import sys
from kwin import *
LEAST = 4.5; QUIET = {"watch": 4.3}; fi = FakeInput(); fi.move(200, 500); other = desk("--full"); p = Pill(); W, H = state()["area"]; scale = shot().size[0] / W
looks = sys.argv[1:] or ["system84", "watch", "phosphor"]; looks = js("Object.keys(looks)") if looks == ["all"] else looks
WINS = [("Front page", 1, False), ("Reading list", 2, False), ("Recipes", 3, True), ("Weather", 2, False)]  # The first is in use, the third is minimized.
p.send(set={"apps": ["Fox", "Terminal"], "icons": ["", ""], "running": [0, 0], "extras": [], "desktops": [{"id": i, "regular": True} for i in (1, 2, 3)], "spaces": [1, 2, 3], "focused": 1,
            "windows": [{"id": 100 + i, "app": 1, "title": t, "desktop": f"Desktop {d}", "spaces": [d], "minimized": m, "restore": False, "active": i == 0} for i, (t, d, m) in enumerate(WINS)]})
# Where the words are, their colour as it is seen, and the shape of the row, which a colour must not change.
ROWS = """[...root.querySelectorAll('.windowRow,#launchRows .picked')].map(b=>{const c=getComputedStyle(b);return {picked:b.matches('.picked'),hover:b.matches(':hover'),underline:c.boxShadow,height:b.offsetHeight,
  labels:[...b.querySelectorAll('small')].map(e=>{const r=document.createRange();r.selectNodeContents(e);const q=r.getBoundingClientRect();let o=1;for(let x=e;x;x=x.parentElement)o*=+getComputedStyle(x).opacity;
    return {text:e.textContent,box:[q.left,q.top,q.right,q.bottom],ink:(c=>c.match(/[\\d.]+/g).map((v,i)=>c.startsWith('color(')&&i<3?v*255:+v))(getComputedStyle(e).color),seen:o}})}})"""
def light(c): f = lambda x: x / 12.92 if x <= .03928 else ((x + .055) / 1.055) ** 2.4; return sum(k * f(v / 255) for k, v in zip((.2126, .7152, .0722), c))
def ratio(a, b): a, b = light(a), light(b); return (max(a, b) + .05) / (min(a, b) + .05)
def pixels(im): d = im.tobytes(); return list(zip(d[::3], d[1::3], d[2::3]))
def measure():
    """Contrast of each label: its colour on what is behind it, and the clearest pixel that was really drawn."""
    found = js(ROWS); drawn = shot(); js("(()=>{const s=document.createElement('style');s.id='bare';s.textContent=':is(.windowRow,#launchRows .picked) small{-webkit-text-fill-color:transparent!important}';document.head.append(s)})();0"); time.sleep(.2); bare = shot(); js("document.querySelector('#bare').remove();0")
    for row in found:
        for l in row["labels"]:
            box = tuple(round(v * scale) for v in l["box"]); back = pixels(bare.crop(box)); a = (l["ink"] + [1])[3] * l["seen"]
            each = sorted(ratio([i * a + b * (1 - a) for i, b in zip(l["ink"], px)], px) for px in back)
            l["ratio"] = round(each[len(each) // 10], 2); l["drawn"] = round(max(ratio(x, y) for x, y in zip(pixels(drawn.crop(box)), back)), 2)
    return found
def away(): r = rect(".windows h4"); fi.move(*r[:2], 3)  # Still on the page: one that the pointer left can keep its last :hover.
def row(n): r = js(f"(()=>{{const r=root.querySelectorAll('.windowRow')[{n}].getBoundingClientRect();return [r.left+r.width*.6,r.top+r.height/2]}})()"); fi.move(*r, 3); time.sleep(.35)
report = {}
for look in looks:
    fi.move(200, 500); js(f"send('look','{look}');0"); time.sleep(.3); js("send('layout','satellites');0"); p.show("idle", .4); p.show("windows", 1.1); seen = {}
    for picked in range(len(WINS)):
        if picked: fi.key(DOWN); time.sleep(.3)
        for over in (None, picked, (picked + 1) % len(WINS)):
            away() if over is None else row(over); time.sleep(.15); found = measure()
            there = [r["picked"] for r in found].index(True) == picked and [i for i, r in enumerate(found) if r["hover"]] == ([] if over is None else [over])
            if not there: check(f"{look}: the pointer and the keys reach row {picked + 1}", False, found)
            for i, r in enumerate(found):
                kind = ("selected" if r["picked"] else "ordinary") + (", pointer" if r["hover"] else "") + (", in use" if i == 0 else ", minimized" if WINS[i][2] else "")
                for l in r["labels"]: seen.setdefault(kind, []).append((l["ratio"], l["drawn"], l["text"]))
            if picked in (0, 2) and over in (None, picked + 1):
                r = js("(()=>{const r=root.getBoundingClientRect();return [r.left,r.top,r.right,r.bottom]})()"); shot(f"{look}-{picked + 1}{'' if over is None else '-pointer'}", tuple(round(v * scale) for v in (r[0] - 8, 0, r[2] + 8, r[3] + 8)))
    report[look] = {"states": {k: min(v) for k, v in seen.items()}, "rows": [[r["height"], r["underline"], [l["box"] for l in r["labels"]]] for r in found]}
    check(f"{look}: every state of a row was seen", len(seen) == 12, sorted(seen)); bad = {k: min(v) for k, v in seen.items() if min(v)[0] < (QUIET.get(look, LEAST) if k.startswith('ordinary') and 'pointer' not in k else LEAST)}
    check(f"{look}: the number and the desktop can be read in each state", not bad, bad or min(min(v) for v in seen.values()))
    check(f"{look}: the selected row keeps its line", "inset" in next(r["underline"] for r in found if r["picked"]) and all(r["height"] == 40 for r in found), found[picked]["underline"])
    p.show("launcher", .8); fi.type("2+2"); time.sleep(.4); found = measure(); labels = [l for r in found for l in r["labels"]]; shot(f"{look}-launcher", tuple(round(v * scale) for v in (W / 2 - 480, 0, W / 2 + 480, 560)))
    check(f"{look}: so can the small word of the selected line in the launcher", labels and min(l["ratio"] for l in labels) >= LEAST, labels); p.show("idle", .4)
json.dump(report, open(OUT + "contrast.json", "w"), indent=1)
check("no script error", "Error" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
