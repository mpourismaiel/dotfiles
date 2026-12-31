#!/usr/bin/env python3
"""The launcher of the web pill: favorites, pins and the right-click menu, in the real pill.

Every app is made up, in a data folder of its own, and starts a script that only writes a line.
launcher.json is what the native launcher uses too, so each step looks at that file as well."""
import glob, sys
from shell import *
SATELLITES = "satellites" in sys.argv and sys.argv.remove("satellites") is None  # the same, below the Satellites bar
SHARE = "/tmp/share"; os.makedirs(SHARE)
for name in os.listdir("/usr/share"):
    if name != "applications": os.symlink("/usr/share/" + name, SHARE + "/" + name)
APPS = {"atlas": "Atlas", "beacon": "Beacon", "compass": "Compass", "dune": "Dune", "ember": "Ember", "fable": "Fable", "grove": "Grove", "harbor": "Harbor", "org.demo.Iris-2": "Iris",
        "odd name (é) & co": "Juniper <b>\"&\"</b>", "constructor": "Kite", **{f"extra{i:02}": f"Zeta {i:02}" for i in range(24)}}
COLORS = ["d9644a", "3f7fb5", "5b9a5e", "c79a3a", "8a62b8", "3a9d98", "b5557f", "6b7688"]
def app(id, name, i, actions=()):
    icon = f"/tmp/icons/{i}.svg"; put(icon, f'<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64"><rect x="4" y="4" width="56" height="56" rx="15" fill="#{COLORS[i % 8]}"/><circle cx="32" cy="32" r="{10 + i % 5 * 2}" fill="#fff" fill-opacity=".85"/></svg>')
    run_ = lambda what: f'{HOME}/bin/started "{id}" {what}'
    put(f"{SHARE}/applications/{id}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec={run_('app')} %U\nIcon={icon}\n" + ("Actions=" + "".join(a + ";" for a, _ in actions) + "\n" if actions else "")
        + "".join(f"\n[Desktop Action {a}]\nName={n}\nExec={run_(a)}\n" for a, n in actions))
ACTIONS = {"ember": [("new-window", "New window"), ("private", "New private window")], "org.demo.Iris-2": [("one", "Open <i>recent</i>")]}
for i, (id, name) in enumerate(APPS.items()): app(id, name, i, ACTIONS.get(id, ()))
put(HOME + "/bin/started", "#!/bin/sh\necho \"$1|$2|$#\" >> /out/started.log\n", 0o755)
started = lambda: [l.strip() for l in open(OUT + "started.log")] if os.path.exists(OUT + "started.log") else []
os.environ["XDG_DATA_DIRS"] = SHARE
fi = FakeInput(); fi.move(300, 900); other = desk("--plain")
def quit(p): os.killpg(p.pid, signal.SIGTERM); wait(lambda: not procs("qs -p") and not procs("probe.py"), 8)
def up(): p = start("--web"); check("the web pill is up", wait(lambda: state().get("ready"), 30)); SATELLITES and (js("send('layout','satellites');0"), time.sleep(.6)); wait(lambda: js("launchApps.length") == len(APPS), 10); return p
def opened():
    if page() != "idle": js("send('open','idle');0"); wait(lambda: page() == "idle")
    ipc("launcher"); ok = wait(lambda: page() == "launcher" and js("!!document.querySelector('#launchRows button')") and state()["active"]); time.sleep(.6); return ok
names = lambda: js("[...document.querySelectorAll('#launchRows button[data-action=launchRow]>span:not(.noIcon)')].map(e=>e.textContent)")
focused = lambda: js("document.activeElement?.id") == "launchQuery"
def at(name): return js("(()=>{const b=[...document.querySelectorAll('#launchRows button')].find(b=>b.querySelector('span:not(.noIcon)')?.textContent===%s);if(!b)return null;b.scrollIntoView({block:'nearest',behavior:'instant'});const r=b.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % json.dumps(name))
def right(name=None, xy=None): fi.move(*(xy or at(name)), 4); time.sleep(.05); fi.button(1, 0x111); time.sleep(.04); fi.button(0, 0x111); time.sleep(.2)

# ---- a home where the native launcher was used before ----
p = start(); time.sleep(3); quit(p)
path = glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True)[0]
kept = lambda: json.load(open(path))
def seed(**more): now = kept(); now.update(more); json.dump(now, open(path, "w")); return now
FAVORITES = ["ember", "gone.app", "atlas", "org.demo.Iris-2", "constructor"]; PINS = ["dune", "also.gone", "atlas"]
first = seed(favorites=FAVORITES, pinned=PINS, emojiFavorites=["🌵"], snake={"best": 41}, orbitZones=["Asia/Tokyo"])
p = up()

def menu(): return js("(()=>{const m=document.querySelector('#launchMenu');return m&&[...m.querySelectorAll('button span')].map(e=>e.textContent)})()")
def choose(label): fi.click(*js("(()=>{const b=[...document.querySelectorAll('#launchMenu button')].find(b=>b.innerText.trim()===%s),r=b.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % json.dumps(label))); time.sleep(.15)
def lists(name, favorites, pinned, t=4):
    """launcher.json and the page hold exactly these lists."""
    ok = wait(lambda: (kept()["favorites"], kept()["pinned"]) == (favorites, pinned) and js("[launchSaved.favorites,launchSaved.pinned]") == [favorites, pinned], t); check(name, ok, "" if ok else {"want": [favorites, pinned], "file": [kept()["favorites"], kept()["pinned"]], "page": js("launchSaved")})
SHIFT, ALT, F10, MENU, END = 42, 56, 68, 127, 107; VIEW = (560, 0, 1360, 560)
fav, pins = list(FAVORITES), list(PINS)

# ---- favorites as the native launcher left them ----
check("the launcher opens on Favorites", opened() and js("launchTab") == "favorites"); check("in the saved order, without what is not installed", names() == ["Ember", "Atlas", "Iris", "Kite"], names()); shot("01-favorites", VIEW); lists("and nothing was changed by showing them", fav, pins)
check("each has its picture", wait(lambda: js("[...document.querySelectorAll('#launchRows img')].every(i=>i.naturalWidth)&&document.querySelectorAll('#launchRows img').length") == 4))
fi.click(*rect("[data-value=all][role=tab]")[:2]); time.sleep(.2); check("All apps has every app by name", names() == sorted(APPS.values(), key=str.lower), names()); check("the field keeps the keyboard", focused()); check("and all pictures", wait(lambda: js("document.querySelectorAll('#launchRows img').length") == len(APPS), 6)); shot("02-all", VIEW)
fi.key(TAB); check("Tab changes to the other one", js("launchTab") == "favorites" and focused())

# ---- a right-click, and the keyboard after it ----
was = started(); right("Atlas"); shot("03-menu", VIEW); check("a right-click opens a menu and starts nothing", menu() == ["Remove from Favorites", "Unpin from taskbar"] and started() == was and page() == "launcher", menu())
check("the field keeps the keyboard under it", focused()); fi.type("emb"); time.sleep(.3); check("letters typed then close it and search", menu() is None and js("launchField().value") == "emb" and focused(), js("launchField().value"))
fi.key(ENTER); wait(lambda: started() != was, 5); check("and Return starts Ember", started()[len(was):] == ["ember|app|2"], started())
opened(); was = started(); right("Atlas"); fi.key(ESC); check("Escape closes only the menu", menu() is None and page() == "launcher" and focused()); fi.key(DOWN); fi.key(LEFT); fi.type("emb"); time.sleep(.2); fi.key(ENTER); wait(lambda: started() != was, 5); check("then typing and Return work as before", started()[len(was):] == ["ember|app|2"], started())
opened(); was = started(); right("Atlas"); fi.click(*at("Kite")); time.sleep(.3); check("a click beside it closes it and starts nothing", menu() is None and started() == was and page() == "launcher" and focused(), started())
right("Atlas"); right("Ember"); check("a right-click on another app moves it there", menu() == ["New window", "New private window", "Remove from Favorites", "Pin to taskbar"], menu()); shot("04-actions", VIEW)
fi.click(*at("Kite")); time.sleep(.2); fi.click(*at("Kite")); check("the next click starts that app", wait(lambda: started()[len(was):] == ["constructor|app|2"], 5), started())
opened(); js("window.__m=0;document.addEventListener('contextmenu',()=>__m++);0"); right(xy=rect("#launchQuery")[:2]); check("the field has no menu of its own", menu() is None and focused() and js("__m") == 1)

# ---- the actions of an app ----
was = started(); right("Ember"); choose("New private window"); check("an action of the app runs", wait(lambda: started()[len(was):] == ["ember|private|2"], 5), started()); check("and closes the page", wait(lambda: page() == "idle"))
opened(); was = started(); right("Iris"); check("a name with tags in it is text", "Open <i>recent</i>" in menu(), menu()); choose("Open <i>recent</i>"); check("and its action runs", wait(lambda: started()[len(was):] == ["org.demo.Iris-2|one|2"], 5), started())
was = started(); js("""for(const m of [{id:'ember',action:'sh -c id'},{id:'nobody',action:'private'},{id:'atlas',action:'private'},{id:'ember'},'ember'])send('appAction',m);send('launchPath','/bin/sh');send('favorite',{id:'nobody',on:true});send('pinApp',{id:'nobody',on:true});send('favorite',{id:'atlas'});send('favoriteMove',{id:'nobody',by:1});send('favoriteMove',{id:'atlas',by:'1'});0""")
time.sleep(.6); check("nothing outside an app's own actions can run", started() == was, started()[len(was):]); lists("and no made-up app is saved", fav, pins)

# ---- add, remove, pin ----
opened(); fi.type("fab"); time.sleep(.2); right("Fable"); shot("05-search-menu", VIEW); check("an app that was searched for has the menu", menu() == ["Add to Favorites", "Pin to taskbar"], menu()); choose("Add to Favorites"); fav.append("fable"); lists("it is added at the end", fav, pins)
check("the search stays as it was", js("launchField().value") == "fab" and focused() and page() == "launcher"); right("Fable"); check("the menu now removes it", menu()[0] == "Remove from Favorites", menu()); choose("Pin to taskbar"); pins.append("fable"); lists("a pin is not a favorite", fav, pins)
check("the bar has the pin", wait(lambda: js("data.apps").count("Fable") == 1), js("data.apps")); fi.key(ESC); check("Escape empties the field", js("launchField().value") == "" and page() == "launcher" and "Fable" in names()); fi.type("jun"); time.sleep(.2); right('Juniper <b>"&"</b>'); choose("Add to Favorites"); fav.append("odd name (é) & co"); lists("an odd id is kept whole", fav, pins); fi.key(ESC)
right("Atlas"); choose("Remove from Favorites"); fav.remove("atlas"); lists("removed from Favorites, still pinned", fav, pins); check("the others keep their order", names() == ["Ember", "Iris", "Kite", "Fable", 'Juniper <b>"&"</b>'], names())

# ---- without the pointer ----
fi.move(300, 900); fi.key(RIGHT); fi.key(LEFT); fi.key(SHIFT, F10); check("Shift F10 opens the menu of the picked app", (menu() or [None])[0] == "Open <i>recent</i>" and js("launchMenu.at") == 0, menu()); shot("06-keyboard-menu", VIEW); fi.key(MENU); check("the Menu key closes it", menu() is None)
fi.key(MENU); fi.key(DOWN); fi.key(UP); fi.key(UP); check("the arrows go around", js("launchMenu.at") == 2, js("launchMenu?.at")); fi.key(ENTER); pins.append("org.demo.Iris-2"); lists("Return takes the row", fav, pins); check("the field has the keyboard", focused() and menu() is None)
fi.key(ALT, RIGHT); fav = ["ember", "gone.app", "constructor", "org.demo.Iris-2", "fable", "odd name (é) & co"]; lists("Alt and an arrow move it, past nothing that is not drawn", fav, pins); check("and it stays picked", js("launchShown[launchIndex].name") == "Iris", js("launchIndex"))
was = started(); fi.key(ENTER); check("Return starts the picked app", wait(lambda: started()[len(was):] == ["org.demo.Iris-2|app|2"], 5), started())

opened(); wrong = []
for n in range(3):
    a = at("Iris"); fi.move(a[0] + 40, a[1] + 60, 3); time.sleep(.3); js("launcherPick(%d);0" % names().index("Iris")); fi.key(MENU); fi.key(DOWN); time.sleep(.5); js("launchMenu?.at") == 1 or wrong.append(js("launchMenu?.at")); n == 2 and fi.move(a[0] + 60, a[1] + 50, 3); n == 2 and time.sleep(.2) ; last = js("launchMenu?.at"); fi.key(ESC)
check("a pointer that rests under the menu picks nothing", not wrong, wrong); check("one that moves does", last == 0, last)

# ---- drag to another place ----
opened(); was = started(); a, b = at("Ember"), at("Fable"); fi.move(*a, 3); fi.button(1); fi.move(b[0] + 90, b[1], 14); time.sleep(.2); wide = js("(()=>{const s=document.querySelector('section'),t=document.querySelector('.dragged').getBoundingClientRect(),r=s.getBoundingClientRect();return [s.scrollWidth-s.clientWidth,t.right<=r.right]})()"); fi.move(b[0] + 12, b[1], 4); time.sleep(.2); shot("07-drag", VIEW); fi.button(0); shown = ["Kite", "Iris", "Fable", "Ember", 'Juniper <b>"&"</b>']; check("a favorite can be dragged", wait(lambda: names() == shown), names()); fav = ["constructor", "gone.app", "org.demo.Iris-2", "fable", "ember", "odd name (é) & co"]; lists("the new order is saved, and what is not installed keeps its place", fav, pins); check("a tile stops at the side of the page", wide[1] and wide[0] <= 0, wide); check("a drag starts nothing", started() == was and page() == "launcher", started())
a = at("Kite"); fi.move(*a, 3); fi.button(1); fi.move(b[0], b[1], 8); fi.key(ESC); fi.button(0); time.sleep(.2); check("Escape puts it back", names() == shown and page() == "launcher" and started() == was, names()); lists("and saves nothing", fav, pins); fi.click(*at("Kite")); check("a click still starts it", wait(lambda: started()[len(was):] == ["constructor|app|2"], 5), started())

# ---- at the edges ----
opened(); fi.key(TAB); inside = lambda: js("(()=>{const m=document.querySelector('#launchMenu').getBoundingClientRect(),p=root.getBoundingClientRect();return m.left>=p.left&&m.right<=p.right&&m.top>=p.top&&m.bottom<=p.bottom&&m.height>60})()")
box = js("(()=>{const r=document.querySelector('section').getBoundingClientRect();return [r.left,r.top,r.right,r.bottom]})()"); out = []
for x, y in ((box[2] - 30, box[3] - 20), (box[0] + 12, box[3] - 20), (box[2] - 30, box[1] + 150)):
    right(xy=(x, y)); out.append(bool(menu()) and inside()); x != box[0] + 12 and shot("08-edge-%d" % len(out), VIEW); fi.key(ESC)
check("the menu is whole at every edge", out == [True] * 3, out); [fi.key(DOWN) for _ in range(12)]; check("the arrows scroll the picked app into view", js("(()=>{const b=document.querySelector('#launchRows .picked').getBoundingClientRect(),s=document.querySelector('section').getBoundingClientRect();return b.top>=s.top-1&&b.bottom<=s.bottom+1})()"))
fi.type("12*3"); time.sleep(.2); check("sums still work", "36" in names(), names()); right("36"); check("and have no app menu", menu() is None); fi.key(ESC); fi.type("cal"); time.sleep(.2); check("so do pages", "Calendar" in names(), names()); fi.key(ESC)

# ---- fast, and with the page and the pill stopping ----
js("(()=>{for(let i=0;i<21;i++){send('favorite',{id:'dune',on:i%2===0});send('pinApp',{id:'grove',on:i%2===0});send('favoriteMove',{id:'constructor',by:i%2?-1:1})}})();0")
fav = ["org.demo.Iris-2", "gone.app", "constructor", "fable", "ember", "odd name (é) & co", "dune"]; pins.append("grove"); lists("63 changes at once end as the last ones", fav, pins); time.sleep(1.5); lists("and stay so", fav, pins)
wrong = []
for n in range(15):
    js("(()=>{for(let i=0;i<9;i++)send('favorite',{id:'harbor',on:i%%2===%d})})();send('open','idle');0" % (n % 2)); want = fav + ["harbor"] * (n % 2 == 0); ipc("launcher")
    if not wait(lambda: kept()["favorites"] == want and js("launchSaved.favorites") == want, 3): wrong.append((n, kept()["favorites"], js("launchSaved.favorites")))
check("9 quick changes and closing, 15 times", not wrong, wrong); fav.append("harbor"); lists("the last one counts", fav, pins)
opened()
for name in ("Beacon", "Compass", "Grove"): fi.type(name[:4].lower()); time.sleep(.12); fi.key(MENU); fi.key(ENTER); fi.key(ESC)
fav += ["beacon", "compass", "grove"]; lists("three added by keyboard without a pause", fav, pins); js("send('favorite',{id:'beacon',on:false});0"); fav.remove("beacon"); ask({"stop": 1}); wait(lambda: state().get("crashes") and state().get("ready"), 15); time.sleep(.5); lists("the page dies right after a change", fav, pins, 8)
js("send('pinApp',{id:'grove',on:false});0"); pins.remove("grove"); time.sleep(.1); one = procs("tests/web/probe.py"); os.kill(one[0], signal.SIGKILL); wait(lambda: procs("tests/web/probe.py") != one and state().get("ready"), 20); time.sleep(.5); lists("so does the window", fav, pins, 8)
others = lambda: {k: v for k, v in kept().items() if k not in ("favorites", "pinned")}; check("no other setting changed", others() == {k: v for k, v in first.items() if k not in ("favorites", "pinned")}, others())
quit(p); p = up(); lists("a new start has them", fav, pins); opened(); check("in the same order", names()[:4] == ["Iris", "Kite", "Fable", "Ember"], names())
app("gone.app", "Moss", 5); fav_shown = wait(lambda: names()[:3] == ["Iris", "Moss", "Kite"], 12); check("an app that is installed again is back in its place", fav_shown, names()); os.remove(SHARE + "/applications/gone.app.desktop"); wait(lambda: "Moss" not in names(), 12)

# ---- the native launcher and back ----
quit(p); p = start(); time.sleep(3); ipc("launcher"); time.sleep(1.5); shot("09-native", (460, 0, 1460, 560)); check("the native launcher keeps them", (kept()["favorites"], kept()["pinned"]) == (fav, pins), kept()["favorites"])
native = lambda x, y, row: (right(xy=(x, y)), fi.click(x + 60, y + 46 + 35 * row), time.sleep(.4))  # Its tiles are 119 wide, five in a row.
right(xy=(1079, 334)); shot("09-native-menu", (460, 0, 1460, 560)); fi.click(1079 + 60, 334 + 46); time.sleep(.4); fav.remove("grove"); check("its menu removes a favorite", kept()["favorites"] == fav, kept()["favorites"])
native(841, 334, 1); pins.append("harbor"); check("and pins an app", kept()["pinned"] == pins, kept()["pinned"])
fi.move(722, 248, 3); fi.button(1); fi.move(850, 250, 24, .02); time.sleep(.3); fi.button(0); time.sleep(.5); fav[0], fav[2] = fav[2], fav[0]; check("a drag there keeps what is not installed, too", kept()["favorites"] == fav, kept()["favorites"]); quit(p)
p = up(); lists("the web pill has all of it", fav, pins); opened(); check("in the native order", names() == ["Kite", "Iris", "Fable", "Ember", 'Juniper <b>"&"</b>', "Dune", "Harbor", "Compass"], names()); shot("09-web-again", VIEW); check("and no other setting changed", others() == {k: v for k, v in first.items() if k not in ("favorites", "pinned")}, others()); quit(p)

# ---- a copy in another folder has settings of its own ----
two = HOME + "/checkout/quickshell/pill"; os.makedirs(os.path.dirname(two)); run("sh", "/repo/pill/copy-pill.sh", two); run("chmod", "-R", "u+w", two); put(two + "/webhost.py", open(PILL + "/webhost.py").read()); before = open(path).read()
p = background("qs.log", "sh", two + "/run-pill.sh", "--web"); check("a pill from another folder starts", wait(lambda: state().get("ready"), 30)); time.sleep(3); js("send('open','launcher');0"); wait(lambda: page() == "launcher"); time.sleep(.6)
check("without the favorites of the first", js("launchSaved") == {"favorites": [], "pinned": []} and js("launchTab") == "all", js("launchSaved")); fi.click(*rect("[data-value=favorites][role=tab]")[:2]); time.sleep(.2); check("an empty list says what to do", "No favorites yet" in text(), text()); shot("10-empty", VIEW); fi.key(ENTER); check("Return on it does nothing", page() == "launcher")
fi.click(*rect(".launchNone button")[:2]); time.sleep(.2); right("Dune"); choose("Add to Favorites"); time.sleep(.8); mine = [f for f in glob.glob(HOME + "/.local/state/**/launcher.json", recursive=True) if f != path]; check("a change there goes to its own file", len(mine) == 1 and json.load(open(mine[0]))["favorites"] == ["dune"], mine); check("and the first file is untouched", open(path).read() == before); quit(p)

# ---- light, dark, and nothing at all ----
seed(favorites=[], pinned=["constructor", "toString"]); p = up(); opened(); check("without favorites it opens on All apps", js("launchTab") == "all" and len(names()) == len(APPS)); js("send('favorite',{id:'ember',on:true});send('favorite',{id:'dune',on:true});send('favorite',{id:'atlas',on:true});0"); lists("favorites start from nothing", ["ember", "dune", "atlas"], ["constructor", "toString"])
for look_ in sys.argv[1:] or ("popup", "system84", "watch", "horizon"):
    js("send('look','%s');0" % look_); time.sleep(2.6); opened(); right("Ember"); fi.key(DOWN); time.sleep(.4); shot("look-" + look_, VIEW); fi.key(ESC); fi.key(ESC)
quit(p); bad = [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and ("WebPill" in l or "ids.js" in l or "Launcher" in l) or "Traceback" in l]; check("no warnings", not bad, bad[:5]); finish()
