#!/usr/bin/env python3
"""The buttons on the cards of the native Notifications panel, which "Replies and actions" opens from the web Inbox.

The real pill with made-up notifications from this test, which also listens to what is answered: no app is behind them.
The copy in the empty home gets one IPC call that says where each button is. SCALE=1.5 checks fractional scaling too."""
from PIL import ImageChops, ImageStat
from shell import *
LEAST = 28
s = open(PILL + "/NotificationHistory.qml").read(); assert s.count("    Flickable {\n        id: flick\n") == 1
put(PILL + "/NotificationHistory.qml", s.replace("import QtQuick.Layouts\n", "import QtQuick.Layouts\nimport Quickshell.Io\n", 1).replace("    Flickable {\n        id: flick\n", '''    IpcHandler {
        target: "notices"
        function back(): void { for (const n of root.notifs.saved.slice()) root.notifs.toggleSaved(n); }
        function boxes(): string {
            const out = [], box = e => { const a = e.mapToItem(null, 0, 0), b = e.mapToItem(null, e.width, e.height); return [a.x, a.y, b.x, b.y]; };
            const walk = (e, card) => {
                if (!e.visible) return;
                if (e.actionButtons !== undefined) card = e;
                const what = String(e), id = card && card.notification ? card.notification.id : 0;
                if (card && e.accessibleName !== undefined) { out.push([id, "save", box(e)]); return; }
                if (card && what.startsWith("QQuickMouseArea") && (e.hoverEnabled || e.parent === card)) out.push([id, e.parent === card ? "card" : e.parent.action ? e.parent.action.identifier : "close", box(e)]);
                if (card && what.startsWith("QQuickTextInput")) out.push([id, "reply", box(e)]);
                for (const c of e.children) walk(c, card);
            };
            walk(groupsCol, null);
            return JSON.stringify({ boxes: out, inbox: root.notifs.inbox.map(n => n.id), later: root.notifs.saved.map(n => n.id), view: box(flick), sel: root.sel, top: flick.contentY });
        }
    }
    Flickable {
        id: flick
'''))
fi = FakeInput(); fi.move(300, 900); other = desk("--plain"); shell = start("--web"); check("the web pill is up", wait(lambda: state().get("ready"), 30)); time.sleep(3); scale = shot().size[0] / state()["area"][0]
BUS = Gio.bus_get_sync(Gio.BusType.SESSION); heard = []; loop = GLib.MainLoop()
def listen():
    c = GLib.MainContext.new(); c.push_thread_default(); BUS.signal_subscribe(None, "org.freedesktop.Notifications", None, None, None, 0, lambda *a: heard.append((a[4], *a[5].unpack()))); GLib.MainLoop.new(c, False).run()
threading.Thread(target=listen, daemon=True).start(); time.sleep(.3)
def notify(title, text, *actions, **hints):
    return BUS.call_sync("org.freedesktop.Notifications", "/org/freedesktop/Notifications", "org.freedesktop.Notifications", "Notify", GLib.Variant("(susssasa{sv}i)", ("Chat", 0, "", title, text, list(actions), {"resident": GLib.Variant("b", True), **hints}, 1)), None, 0, 5000, None).unpack()[0]
LONG = "The train leaves from another platform today. Please be there ten minutes early, and bring the tickets, the blue bag and something to read."
ACTS = ("default", "Open", "yes", "Accept", "no", "Decline")
ids = [notify("Library", "Your book is ready."), notify("Robin", "Lunch at one?", *ACTS), notify("Sam", LONG, *ACTS), notify("Alex", "Are you awake?", *ACTS, "inline-reply", "Reply")]; book, robin, sam, alex = ids
def look():
    said = run("qs", "ipc", "-p", PILL + "/init.qml", "call", "notices", "boxes").stdout  # Nothing while the panel is closed.
    return json.loads(said) if said.startswith("{") else {"boxes": [], "inbox": [], "later": [], "view": [0, 0, 0, 0]}
def find(id, what):
    for _ in range(40):
        now = look(); b = next((b for i, w, b in now["boxes"] if (i, w) == (id, what)), None)
        if not b or now["view"][1] <= b[1] and b[3] <= now["view"][3]: return b
        fi.scroll(-15 if b[1] < now["view"][1] else 15); time.sleep(.12)
def open_panel(): ipc("inbox"); wait(lambda: page() == "inbox", 5); time.sleep(.8); press_js("root.querySelector('[data-value=inbox].quiet')"); wait(lambda: page() == "idle"); time.sleep(1.2)
def press_js(e): r = js("(()=>{const e=%s;e.scrollIntoView({block:'center',behavior:'instant'});const r=e.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % e); fi.click(*r)
mid = lambda r: ((r[0] + r[2]) / 2, (r[1] + r[3]) / 2)
def points(b, c=.3): l, t, r, d = b; e = 1.5; k = min(r - l, d - t) / 2 * c + 1.5; x, y = mid(b); return {"middle": (x, y), "left": (l + e, y), "right": (r - e, y), "top": (x, t + e), "bottom": (x, d - e), "top left": (l + k, t + k), "bottom right": (r - k, d - k)}
def press(at, hold=.12): n = len(heard); fi.move(*at, 3); time.sleep(.06); fi.button(1); time.sleep(hold); fi.button(0); time.sleep(.3); return [h[1:] for h in heard[n:] if h[0] == "ActionInvoked"]
crop = lambda b: tuple(round(v * scale) for v in b); differs = lambda a, b: round(sum(ImageStat.Stat(ImageChops.difference(a, b)).mean), 1)
def picture(name): v = look()["view"]; shot(name, crop((v[0] - 20, 0, v[2] + 20, v[3] + 20)))

time.sleep(7); open_panel(); now = look(); check("Replies and actions opens the native panel with all four", now["inbox"] == ids[::-1], now); picture("01-rest")
sizes, faint = {}, {}
for name, what in (("bookmark", "save"), ("×", "close"), ("Accept", "yes"), ("Decline", "no")):
    b = find(sam, what); c = find(sam, "card"); fi.move(c[0] + 20, c[3] - 8, 2); time.sleep(.3); plain = shot(crop=crop(b)); fi.move(*mid(b), 4); time.sleep(.4); over = shot(crop=crop(b)); picture("02-" + what); fi.button(1); time.sleep(.2); down = shot(crop=crop(b)); fi.move(c[0] + 20, c[3] + 300, 2); fi.button(0); time.sleep(.2)
    sizes[name] = [round(b[2] - b[0], 1), round(b[3] - b[1], 1)]; faint[name] = differs(plain, over), differs(over, down)
check(f"each button is at least {LEAST} high and wide", all(min(v) >= LEAST for v in sizes.values()), sizes); check("each answers the pointer and the press", all(a > 8 and b > 3 for a, b in faint.values()), faint)
for name, what in (("Accept", "yes"), ("Decline", "no")):
    wrong = {k: got for k, at in points(find(sam, what)).items() if (got := press(at)) != [(sam, what)]}; check(f"{name}: each place on it answers once, and the card stays shut", not wrong, wrong)
b, c = find(sam, "yes"), find(sam, "no"); got = press(((b[2] + c[0]) / 2, mid(b)[1])); check("a press between them does nothing, and does not open the card either", not got, got)
b = find(sam, "save"); d = find(sam, "close"); got = press(((b[2] + d[0]) / 2, mid(b)[1])); check("nor does one between the bookmark and ×", not got, got)
c = find(sam, "card"); got = press((c[0] + 20, c[3] - 6)); check("the card itself opens it once", got == [(sam, "default")], got); look()["boxes"] or open_panel()
wrong = {}
for k in points(find(sam, "save")):
    got = press(points(find(sam, "save"))[k]); now = look()
    if got or now["later"] != [sam]: wrong[k] = (got, now["later"])
    run("qs", "ipc", "-p", PILL + "/init.qml", "call", "notices", "back"); time.sleep(.3)
check("bookmark: each place on it saves that one once, and the card stays shut", not wrong, wrong)

# ---- a new one arrives during a press, and pushes the others down ----
at = mid(find(robin, "yes")); n = len(heard); fi.move(*at, 3); fi.button(1); time.sleep(.1); new = notify("Kim", LONG, *ACTS); time.sleep(.4); fi.button(0); time.sleep(.4); got = [h[1:] for h in heard[n:] if h[0] == "ActionInvoked"]; check("an action goes to the one that was pressed or to none", got in ([], [(robin, "yes")]), got)
time.sleep(6); before = look()["inbox"]; at = mid(find(new, "close")); fi.move(*at, 3); fi.button(1); time.sleep(.1); newer = notify("Lee", LONG, *ACTS); time.sleep(.4); fi.button(0); time.sleep(.4); now = look()["inbox"]; check("× never forgets another one", set(before) | {newer} == set(now) | ({new} - set(now)), [before, now])
time.sleep(6)
for id in (newer, new):
    if id in look()["inbox"]: press(mid(find(id, "close")))
for k in ("left", "bottom right", "middle"):
    extra = notify("Short", "One line.", *ACTS); time.sleep(6); before = look()["inbox"]; got = press(points(find(extra, "close"))[k]); now = look()["inbox"]; check(f"× at its {k} forgets that one only, and opens nothing", now == [i for i in before if i != extra] and not got, [before, now, got])

# ---- reply, keys, wheel ----
b = find(alex, "reply"); got = press(mid(b)); fi.type("yes"); n = len(heard); fi.key(ENTER); time.sleep(.4); got += [h for h in heard[n:]]; check("a reply is written and sent once, and opens nothing", [h for h in got if h[0] == "NotificationReplied"] == [("NotificationReplied", alex, "yes")] and not [h for h in got if h[0] == "ActionInvoked" or h[1:] == ("default",)], got)
time.sleep(.3); 
fi.key(ESC); fi.key(ESC); time.sleep(.8); open_panel(); fi.key(DOWN); fi.key(RIGHT); fi.key(RIGHT); time.sleep(.3); picture("03-keys"); first = look()["inbox"][0]; n = len(heard); fi.key(ENTER); time.sleep(.4); got = [h[1:] for h in heard[n:] if h[0] == "ActionInvoked"]; check("Down, Right, Right and Return press Decline", got == [(first, "no")], got)
bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and "Notification" in l]; check("no warnings from the cards", not bad, bad[:6])
os.killpg(shell.pid, signal.SIGTERM); time.sleep(1); finish()
