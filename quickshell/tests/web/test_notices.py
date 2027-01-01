#!/usr/bin/env python3
"""The buttons on the cards in Inbox and Later: each answers the pointer, and a press anywhere on it counts once.

The host alone with made-up notifications. Nothing is opened, saved or dismissed: every press is a real one from
KWin, and what the page asks for is read from the host's answers. Name looks to try only those, or "all".
SCALE=1.5 checks fractional scaling too. Pictures of the pointer on a button are made for each look."""
import sys
from PIL import ImageChops, ImageStat
from kwin import *
LEAST = 28; fi = FakeInput(); fi.move(200, 900); other = desk("--full"); p = Pill(); scale = shot().size[0] / state()["area"][0]
looks = sys.argv[1:] or ["editorial", "robot", "system84", "phosphor", "watch", "ants", "cyberpunk"]; looks = js("Object.keys(looks)") if looks == ["all"] else looks
LONG = "The train leaves from another platform today.\nPlease be there ten minutes early, and bring the tickets and the blue bag."
def alert(id, app, title, text, ago, opens=""): return {"id": str(id), "app": app, "title": title, "text": text, "opens": opens, "at": NOW - ago * 60}
ALERTS = [alert(1, "Chat", "Robin", "Lunch at one?", 4, "Open"), alert(2, "Chat", "Robin", LONG, 6, "Open"), alert(3, "Chat", "Robin", "Are you awake?", 9, "Open"), alert(4, "Chat", "Sam", LONG, 12, "Open"),
          alert(5, "Mail", "Library", "Your book is ready.", 15), alert(6, "Agenda", "Team sync", "Starts in five minutes.", 20, "Join")] + [alert(10 + i, "Notes", f"List {i + 1}", "One line changed.", 30 + i) for i in range(5)]
LATER = [{**a, "id": "9" + a["id"]} for a in ALERTS[:5]]
WINDOW = DATA["windows"][0]
p.send(set={"alerts": ALERTS, "later": LATER}); js("send('layout','satellites');0"); time.sleep(.4)

ACTS = ("dismiss", "saveAlert", "forgetAlert", "openAlert")
def asked(since): return [(m["action"], m["value"].get("ids", m["value"])) for m in p.said[since:] if m["event"] == "action" and m["action"] in ACTS]
def inbox(later=False): p.show("idle", .4); p.show("inbox", .9); later and (fi.click(*rect("[data-value=later]")[:2]), time.sleep(.4)); rest()
def rest(): r = js("(()=>{const r=root.getBoundingClientRect();return [r.left+r.width/2,r.bottom-4]})()"); fi.move(*r, 3); time.sleep(.3)
def find(row, button):
    """A button by the words of its line: its box, its corners' size, and the box of the line."""
    f = js("""(()=>{const line=[...root.querySelectorAll('.notice .app,.notice .line,.notice .more')].find(l=>l.textContent.includes(%s)), b=line&&(line.matches(%s)?line:line.querySelector(%s));
      if(!b)return null;const box=e=>{const r=e.getBoundingClientRect();return [r.left,r.top,r.right,r.bottom]};
      const s=root.querySelector('section'),v=box(s),r=box(b),top=s.scrollTop;if(r[1]<v[1]+4||r[3]>v[3]-4)b.scrollIntoView({block:'center',behavior:'instant'});
      return {still:s.scrollTop===top,box:box(b),round:Math.min(parseFloat(getComputedStyle(b).borderTopLeftRadius)||0,b.offsetHeight/2),line:box(line.closest('.line,.app')||line),seen:+getComputedStyle(b.closest('.triage')||b).opacity,hover:b.matches(':hover')}})()""" % (json.dumps(row), json.dumps(button), json.dumps(button)))
    if f and not f.pop("still"): time.sleep(.05); return find(row, button)
    return f
def crop(box): return tuple(round(v * scale) for v in box)
def picture(name): r = js("(()=>{const r=root.getBoundingClientRect();return [r.left-8,0,r.right+8,r.bottom+8]})()"); return shot(name, crop(r))
def differs(a, b): return round(sum(ImageStat.Stat(ImageChops.difference(a, b)).mean), 1)
def press(x, y, hold=.17): n = len(p.said); fi.move(x, y, 3); time.sleep(.06); fi.button(1); time.sleep(hold); fi.button(0); time.sleep(.14); return asked(n)
def points(f):
    l, t, r, b = f["box"]; e = 1.5; c = f["round"] * .3 + 1.5; x, y = (l + r) / 2, (t + b) / 2
    return {"middle": (x, y), "left": (l + e, y), "right": (r - e, y), "top": (x, t + e), "bottom": (x, b - e), "top left": (l + c, t + c), "top right": (r - c, t + c), "bottom left": (l + c, b - c), "bottom right": (r - c, b - c)}
def body(f): l, t, r, b = f["line"]; fi.move(l + 60, (t + b) / 2, 2); time.sleep(.25)

LATER_B, X, GONE = "[data-action=saveAlert]", "[data-action=dismiss]", "[data-action=forgetAlert]"
def tries(where, controls):
    for name, row, button, want in controls:
        f = find(row, button)
        if not f: check(f"{where} · {name}: it is there", False); continue
        body(f); wrong = {}; f = find(row, button)
        for spot, at in points(f).items():
            got = press(*at)
            if got != [want]: wrong[spot] = got
        check(f"{where} · {name}: nine places on it, each counts once and for the right one", not wrong, wrong or want)
        w, h = f["box"][2] - f["box"][0], f["box"][3] - f["box"][1]; check(f"{where} · {name}: at least {LEAST} high and wide", min(w, h) >= LEAST, [round(w, 1), round(h, 1)])

inbox(); picture("01-rest")
INBOX = [("Later of one chat", "Sam", LATER_B, ("saveAlert", ["4"])), ("× of one chat", "Sam", X, ("dismiss", ["4"])), ("Later of a chat of three", "Robin", LATER_B, ("saveAlert", ["1", "2", "3"])), ("× of a chat of three", "Robin", X, ("dismiss", ["1", "2", "3"])),
         ("Later of an app", "Chat4", LATER_B, ("saveAlert", ["1", "2", "3", "4"])), ("× of an app", "Chat4", X, ("dismiss", ["1", "2", "3", "4"])), ("× of one that does not open", "Library", X, ("dismiss", ["5"])), ("Join", "Team sync", ".opens", ("openAlert", ["6"])),
         ("the words, which open it", "Sam", ".words", ("openAlert", ["4"]))]
tries("Inbox", INBOX)

# ---- just beside a button, and a press that ends somewhere else ----
body(find("Sam", X)); a, b = find("Sam", LATER_B)["box"], find("Sam", X)["box"]; y = (a[1] + a[3]) / 2
check("there is room between Later and ×", b[0] - a[2] >= 3, round(b[0] - a[2], 1)); check("a press between them does nothing", press((a[2] + b[0]) / 2, y) == [])
check("nor one just right of ×", press(b[2] + 2, y) == []); above = press((b[0] + b[2]) / 2, b[1] - 3); check("one just above × does not dismiss it", ("dismiss", ["4"]) not in above and ("saveAlert", ["4"]) not in above, above)
def drag(at, to): n = len(p.said); fi.move(*at, 3); time.sleep(.05); fi.button(1); time.sleep(.1); fi.move(*to, 4); time.sleep(.05); fi.button(0); time.sleep(.15); return asked(n)
mid = lambda r: ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)
check("down on Later and up on × does nothing", drag(mid(a), mid(b)) == []); w = find("Sam", ".words")["box"]; check("nor down on the words and up on ×", drag(mid(w), mid(b)) == [])

# ---- on the way: from the words to Later to ×, nothing moves and nothing hides ----
body(find("Sam", X)); start, path = find("Sam", LATER_B), []
for to in (mid(a), mid(b), mid(a)):
    for i in range(1, 9): fi.move(fi.x + (to[0] - fi.x) / (9 - i), fi.y + (to[1] - fi.y) / (9 - i)); time.sleep(.03); f = find("Sam", LATER_B); path.append((f["seen"], f["box"] == start["box"]))
check("from the words to Later to ×: they stay in sight and in place", all(s > .98 and same for s, same in path), path)
rest(); at = find("Sam", X)["box"]; over = js("!!document.elementFromPoint(%f,%f).closest('.triage')" % mid(at)); check("a hidden button does not take the pointer", find("Sam", X)["seen"] == 0 and not over, [find("Sam", X)["seen"], over])

# ---- opening and closing a chat and an app ----
def unfold(row, button, spots=("middle", "left", "right", "top", "bottom")):
    wrong = []; f = find(row, button)
    for spot in spots:
        before = js("root.querySelectorAll('.notice .line').length"); body(find(row, button)); n = len(p.said); got = press(*points(find(row, button))[spot]); now = js("root.querySelectorAll('.notice .line').length")
        if now == before or got: wrong.append((spot, before, now, got))
    return wrong, [round(f["box"][2] - f["box"][0]), round(f["box"][3] - f["box"][1])]
for name, row, button in (("the number of a chat", "Robin", "button.count"), ("2 more", "2 more", ".more")):
    if row == "2 more": wrong, size = unfold(row, button, ("left",)); body(find("Show less", button)); more = unfold("Show less", button, ("right",)); wrong += more[0]
    else: wrong, size = unfold(row, button)
    check(f"{name} opens and closes from its edges too, and does nothing else", not wrong, wrong); check(f"{name}: at least {LEAST} high and wide", min(size) >= LEAST, size)
if js("root.querySelectorAll('.past').length") == 0: press(*points(find("Robin", "button.count"))["middle"])
tries("An open chat", [("Later of the second message", "another platform", LATER_B, ("saveAlert", ["2"])), ("× of the third message", "Are you awake", X, ("dismiss", ["3"])), ("× of all", "Robin3", X, ("dismiss", ["1", "2", "3"]))]); picture("02-open-chat")
inbox(True); tries("Later", [("× of one chat", "Sam", GONE, ("forgetAlert", ["94"])), ("× of a chat of three", "Robin", GONE, ("forgetAlert", ["91", "92", "93"])), ("× of an app", "Chat4", GONE, ("forgetAlert", ["91", "92", "93", "94"]))]); picture("03-later")

# ---- news while the pointer is there ----
inbox(); busy = threading.Event()
def titles():  # A terminal that changes its title many times a second, as they do.
    i = 0
    while not busy.is_set(): i += 1; p.send(set={"windows": [{**WINDOW, "title": f"Working {i}"}]}); time.sleep(.045)
t = threading.Thread(target=titles); t.start(); body(find("Sam", X)); got = [press(*mid(find("Sam", LATER_B)["box"])) for _ in range(12)]; seen = []
for _ in range(20): f = find("Sam", LATER_B); seen.append((f["seen"] > .98, f["hover"])); time.sleep(.03)
busy.set(); t.join(); check("a window that keeps changing its title takes no press away", got == [[("saveAlert", ["4"])]] * 12, got); check("and does not make the buttons blink", all(a and b for a, b in seen), seen)
body(find("Sam", X)); f = find("Sam", X); fi.move(*mid(f["box"]), 3); n = len(p.said); fi.button(1); time.sleep(.08); p.send(set={"alerts": [alert(30, "Chat", "Alex", "Good morning.", 0, "Open"), *ALERTS]}); time.sleep(.15); fi.button(0); time.sleep(.3)
check("one that arrives during a press: the one that was pressed goes", asked(n) == [("dismiss", ["4"])], asked(n)); check("and the new one shows after it", wait(lambda: "Good morning." in js("root.innerText")))
time.sleep(.5); under = js("(()=>{const b=document.elementFromPoint(%f,%f).closest('button');return b&&[b.matches(':hover'),getComputedStyle(b.closest('.triage')||b).opacity]})()" % (fi.x, fi.y)); check("what is under the pointer then shows it", not under or under == [True, "1"], under)
p.send(set={"alerts": ALERTS}); time.sleep(.5)

# ---- Dismiss all names no ids: the host clears what it has then, so it may not take one that nobody saw ----
ALL = "[data-action=dismiss][data-value='0']"; alls = lambda since: [v for a, v in asked(since) if a == "dismiss"]
def during(at, **change): n = len(p.said); fi.move(*at, 3); time.sleep(.1); fi.button(1); time.sleep(.08); p.send(set=change); time.sleep(.15); fi.button(0); time.sleep(.3); return n
inbox(); n = during(rect(ALL)[:2], alerts=[alert(31, "Chat", "Kim", "Nobody saw this yet.", 0), *ALERTS]); check("one that arrives while Dismiss all is down is not dismissed", alls(n) == [] and "Nobody saw this yet." in js("root.innerText"), alls(n))
n = len(p.said); fi.click(*rect(ALL)[:2]); time.sleep(.2); check("the next press on Dismiss all does it, once", alls(n) == [{"scope": "All"}], alls(n)); p.send(set={"alerts": ALERTS}); time.sleep(.5)
n = during(rect(ALL)[:2], windows=[{**WINDOW, "title": "Another title"}]); check("a window that changes its title does not stop Dismiss all", alls(n) == [{"scope": "All"}], alls(n))
body(find("Robin", X)); n = during(mid(find("Robin", X)["box"]), alerts=[alert(32, "Chat", "Robin", "And this?", 0, "Open"), *ALERTS]); check("× of a chat leaves a message that arrived during the press", asked(n) == [("dismiss", ["1", "2", "3"])] and "And this?" in js("root.innerText"), asked(n)); p.send(set={"alerts": ALERTS}); time.sleep(.5)
body(find("Sam", X)); fi.move(*mid(find("Sam", X)["box"]), 3); fi.button(1); time.sleep(.08); p.send(set={"private": True}); time.sleep(.2); hid = "Sam" not in js("root.innerText"); fi.button(0); time.sleep(.2); check("privacy hides the page at once, also during a press", hid); p.send(set={"private": False}); time.sleep(.5)

# ---- keys ----
fi.key(DOWN); fi.key(DOWN); fi.key(TAB); time.sleep(.3); which = lambda: js("(()=>{const b=document.activeElement;return [b.dataset.action,b.dataset.value&&decodeURIComponent(b.dataset.value),getComputedStyle(b).outlineStyle,b.closest('.triage')?getComputedStyle(b.closest('.triage')).opacity:'1']})()")
now = which(); check("Down and Tab reach a button, and it shows", now[0] == "saveAlert" and now[2:] == ["solid", "1"], now); picture("04-keys")
p.send(set={"alerts": [alert(30, "Mail", "Alex", "Good morning.", 0), *ALERTS]}); time.sleep(.6); check("it stays there when something new arrives", which() == now, which())
n = len(p.said); fi.key(ENTER); time.sleep(.2); check("Return presses it once", asked(n) == [("saveAlert", json.loads(now[1]))], asked(n)); n = len(p.said); fi.key(111); time.sleep(.2); check("Delete dismisses that line", asked(n) == [("dismiss", json.loads(now[1]))], asked(n)); p.send(set={"alerts": ALERTS})

# ---- scrolling with the pointer on a button ----
inbox(); body(find("Sam", X)); fi.move(*mid(find("Sam", X)["box"]), 2); n = len(p.said); top = js("root.querySelector('section').scrollTop"); [(fi.scroll(15), time.sleep(.05)) for _ in range(6)]; time.sleep(.4); check("the wheel on a button scrolls the page and presses nothing", js("root.querySelector('section').scrollTop") > top and asked(n) == [], asked(n))

# ---- every look: the button under the pointer looks different, and pressed again ----
for look in looks:
    js(f"send('look','{look}');0"); time.sleep(.3); js("send('layout','satellites');0"); inbox(); faint, small, moved = {}, {}, []
    for name, row, button in (("Later", "Sam", LATER_B), ("×", "Sam", X), ("the number", "Robin", "button.count"), ("Join", "Team sync", ".opens"), ("2 more", "2 more", ".more")):
        f = find(row, button); body(f); f = find(row, button); plain = shot(crop=crop(f["box"])); fi.move(*mid(f["box"]), 3); time.sleep(.45); g = find(row, button); over = shot(crop=crop(f["box"]))
        if name in ("Later", "×"): picture(f"look-{look}-{'later' if name == 'Later' else 'x'}")
        fi.button(1); time.sleep(.25); down = shot(crop=crop(f["box"])); fi.move(fi.x, f["line"][3] + 60, 2); fi.button(0); time.sleep(.15)
        if g["box"] != f["box"]: moved.append(name)
        d = differs(plain, over), differs(over, down)
        if d[0] < 12 or d[1] < 6: faint[name] = d
        size = [round(f["box"][2] - f["box"][0], 1), round(f["box"][3] - f["box"][1], 1)]
        if min(size) < LEAST: small[name] = size
    check(f"{look}: each button answers the pointer and the press", not faint, faint); check(f"{look}: each is at least {LEAST} high and wide, and stays in place", not small and not moved, [small, moved])
    wide = js("(()=>{const s=root.querySelector('section');return [s.scrollWidth-s.clientWidth,[...root.querySelectorAll('.notice button')].filter(b=>{const r=b.getBoundingClientRect(),a=b.closest('.notice').getBoundingClientRect();return r.right>a.right||r.left<a.left||b.scrollWidth>b.clientWidth+1}).map(b=>b.textContent)]})()"); check(f"{look}: everything fits", wide == [0, []], wide)
check("no script error", "Error" not in open(OUT + "host.err").read()); p.stop(); other.terminate(); finish()
