#!/usr/bin/env python3
"""The whole Pill as a person starts it: a copy as deploy.sh makes it, run-pill.sh --web,
the real qs and its bridges, real KWin, cliphist, PipeWire and Emacs, all in a private
KWin with an empty home. Wi-Fi, Bluetooth, battery and brightness are pretended by fakes.py."""
import glob, http.server
from shell import *
TODAY = time.strftime("%Y-%m-%d"); IN = lambda h: time.strftime("%H:%M", time.localtime(time.time() + h * 3600))
def press(label, tag="button"):
    r = js("(()=>{const e=[...document.querySelectorAll(%s)].find(e=>[e.innerText,e.title,e.ariaLabel].some(t=>(t||'').trim().startsWith(%s))&&e.getBoundingClientRect().width);if(!e)return null;e.scrollIntoView({block:'nearest'});const r=e.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]})()" % (json.dumps(tag), json.dumps(label)))
    if not r: return False
    fi.click(*r); time.sleep(.35); return True
def go(name, call=None, *args):
    if page() != "idle": fi.key(ESC); fi.key(ESC); wait(lambda: page() == "idle"); time.sleep(.3)
    if call: ipc(call, *args)
    ok = wait(lambda: page() == name, 6); time.sleep(.5); return ok
fakes = lambda key: [r for r in rows(OUT + "fakes.log") if key in r]
keys = lambda: "".join(r["key"] for r in rows(OUT + "desk.log") if "key" in r)

# ---- a home folder with made-up things ----
events = [("Team sync", IN(1), IN(2), False, "https://meet.example.com/abc"), ("Dentist <b>\"9\"</b>", IN(3), IN(4), False, ""), ("Public holiday", "", "", True, "")]
put(HOME + "/.cache/quickshell-pill/gcal-events.json", json.dumps({"events": [{"id": str(i), "uid": str(i), "summary": n, "startKey": TODAY, "endKey": TODAY, "startTime": a, "endTime": b, "allDay": d, "days": [TODAY],
    "account": "Personal", "calendar": "Home", "location": "", "description": "", "joinLink": l, "status": "confirmed", "attendees": []} for i, (n, a, b, d, l) in enumerate(events)],
    "window": ["2000-01-01", "2100-01-01"], "fetched": "", "errors": [], "accounts": ["Personal"]}))
put(PILL + "/gcalbridge.py", "import sys\nprint(open(%r).read() if sys.argv[1] in ('read', 'fetch') else '[]')\n" % (HOME + "/.cache/quickshell-pill/gcal-events.json"))
put(HOME + "/org/house.org", f"* TODO Paint the fence\nDEADLINE: <{TODAY}>\n* TODO Call the plumber\nDEADLINE: <{TODAY}>\n")
put(HOME + "/.emacs.d/init.el", "(setq org-agenda-files '(\"~/org\") org-log-done nil make-backup-files nil)\n")
put(HOME + "/bin/spectacle", "#!/bin/sh\necho spectacle >> /out/launched.log\nexit 1\n", 0o755)
weather_log = []
class Sky(http.server.BaseHTTPRequestHandler):
    def do_GET(s):
        weather_log.append(s.path); d = [time.strftime("%Y-%m-%d", time.localtime(time.time() + i * 86400)) for i in range(5)]
        body = json.dumps({"results": [{"name": "Lisbon", "latitude": 38.72, "longitude": -9.14, "timezone": "Europe/Lisbon"}]} if s.path.startswith("/city") else {"timezone": "Europe/Lisbon",
            "current": {"time": d[0] + "T10:00", "temperature_2m": 21, "apparent_temperature": 20, "relative_humidity_2m": 50, "weather_code": 1, "wind_speed_10m": 9},
            "daily": {"time": d, "sunrise": [x + "T07:50" for x in d], "sunset": [x + "T17:20" for x in d], "temperature_2m_max": [22] * 5, "temperature_2m_min": [12] * 5, "weather_code": [1] * 5}}).encode()
        s.send_response(200); s.end_headers(); s.wfile.write(body)
    def log_message(s, *a): pass
sky = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Sky); threading.Thread(target=sky.serve_forever, daemon=True).start()
os.environ.update(PILL_CITY_URL=f"http://127.0.0.1:{sky.server_port}/city", PILL_FORECAST_URL=f"http://127.0.0.1:{sky.server_port}/forecast")
put(HOME + "/bin/krunner", "#!/bin/sh\necho krunner >> /out/launched.log\n", 0o755); put(HOME + "/bin/xdg-open", "#!/bin/sh\necho \"open $1\" >> /out/launched.log\n", 0o755)
for name in ("Paper", "Pencil"): put(HOME + f"/.local/share/applications/{name.lower()}.desktop", f"[Desktop Entry]\nType=Application\nName={name}\nExec={HOME}/bin/{name.lower()} %U\nIcon=accessories-text-editor\n"); put(HOME + f"/bin/{name.lower()}", f"#!/bin/sh\necho {name.lower()} $# >> /out/launched.log\n", 0o755)
def git(*a): run("git", "-C", HOME + "/work/shed", "-c", "user.name=Demo", "-c", "user.email=demo@example.com", *a)
os.makedirs(HOME + "/work/shed"); git("init", "-q")
for n in ("Add a door", "Fix the roof"): put(HOME + "/work/shed/plan.txt", n * 9); git("add", "."); git("commit", "-qm", n)
launched = lambda: open(OUT + "launched.log").read() if os.path.exists(OUT + "launched.log") else ""
put(HOME + "/.config/pipewire/pipewire.conf.d/sinks.conf", "context.objects = [" + "".join('{ factory = adapter args = { factory.name = support.null-audio-sink node.name = "%s" node.description = "%s" media.class = "Audio/%s" audio.position = [ FL FR ] } }' % (a, b, c)
    for a, b, c in (("desk", "Desk speakers", "Sink"), ("tv", "Television", "Sink"), ("mic", "Desk microphone", "Source/Virtual"))) + "]\n")
background("pipewire.log", "pipewire"); time.sleep(.6); background("wireplumber.log", "wireplumber")
background("fakes.err", "python3", "/repo/tests/web/fakes.py", OUT + "fakes.log"); background("emacs.log", "emacs", "--fg-daemon")
fi = FakeInput(); fi.move(300, 900); other = desk("--plain"); time.sleep(2)

# ---- both ways to start; the settings as launcher.json holds them ----
shell = start(); time.sleep(3)
check("run-pill.sh alone starts the native bar and no web pill", not procs("webhost.py") and not procs("probe.py") and procs("init.qml")); shot("00-native", (460, 0, 1460, 200))
path = next(iter(glob.glob(HOME + "/.local/state/quickshell/**/launcher.json", recursive=True)), None); check("it writes its settings", path)
saved = json.load(open(path)); saved.update(orgAgendaEnabled=True, orgAgendaDir=HOME + "/org", pinned=["paper"], productivityDirs=[HOME + "/work"], productivityEmails=["demo@example.com"]); os.killpg(shell.pid, signal.SIGTERM); time.sleep(1); json.dump(saved, open(path, "w"))

shell = start("--web"); check("--web brings the web pill up", wait(lambda: state().get("ready"), 30), open(OUT + "qs.log").read()[-1500:]); time.sleep(4)
shot("01-bar", (460, 0, 1460, 200)); shot("01-whole")
bad = lambda: [l for l in open(OUT + "qs.log").read().splitlines() if ("WARN" in l or "ERROR" in l) and "WebPill" in l]
check("no warnings from WebPill.qml", not bad(), bad()[:8])

# ---- notifications: one service, both ways to see them ----
run("notify-send", "-a", "Chat", "Robin", "Lunch at <b>one</b>? 1 < 2"); time.sleep(.8); shot("02-card", (460, 0, 1460, 300))
check("a notification reaches the web inbox", go("inbox", "notifications") and "Lunch at one" in text(), text()); shot("02-inbox", (460, 0, 1460, 620))
run("notify-send", "-a", "Mail", "Library", "Your book is ready."); check("a new one appears while it is open", wait(lambda: "Your book is ready" in text(), 4)); time.sleep(.8); shot("02-both", (460, 0, 1460, 820))
owner = run("gdbus", "call", "--session", "--dest", "org.freedesktop.DBus", "--object-path", "/", "--method", "org.freedesktop.DBus.GetConnectionUnixProcessID", "org.freedesktop.Notifications").stdout
check("qs owns the notifications", any(str(p) in owner for p in procs("init.qml")), owner)

# ---- keyboard: shortcuts, typing, and the focus back ----
other_focus = lambda: [r["focus"] for r in rows(OUT + "desk.log") if "focus" in r][-1]
fi.key(ESC); fi.key(ESC); wait(lambda: page() == "idle"); check("Escape gives the keyboard back to the app", wait(other_focus, 4)); fi.key(KEYS["q"]); check("and its keys", keys().endswith("q"), keys())
check("the launcher opens", go("launcher", "launcher")); fi.type("pape"); time.sleep(.5); shot("03-launcher", (460, 0, 1460, 560)); check("it lists the apps with icons", "Paper" in text() and js("document.querySelectorAll('#launchRows img').length") > 0, text())
fi.key(ENTER); check("Return starts the app", wait(lambda: "paper 0" in launched(), 5), launched()); check("and closes the page", wait(lambda: page() == "idle"))
check("the same shortcut toggles", go("tray", "tray") and (ipc("tray"), wait(lambda: page() == "idle"))[1])
check("expand opens the dashboard with the keyboard", go("home", "expand") and state()["active"]); shot("03-home", (460, 0, 1460, 300))

# ---- windows ----
check("windows are listed", go("windows", "windows") and press("desk.py") and "Other app" in text(), text()); shot("04-windows", (460, 0, 1460, 560))
check("a window can be minimized", press("•••") and press("Minimize") and wait(lambda: "minimized" in text().lower(), 5), text())
check("a click brings it back", press("", ".windowRow") and wait(other_focus, 5)); fi.key(KEYS["w"]); check("with the keyboard", wait(lambda: keys().endswith("w")), keys())

# ---- calendar and Org ----
check("the clock page has today's meetings", go("clock", "clock") and "Team sync" in text() and 'Dentist <b>"9"</b>' in text(), text()); check("and the Org tasks from Emacs", wait(lambda: "Paint the fence" in text(), 25), text()); shot("05-clock", (460, 0, 1460, 900))
js("send('open','agenda');0"); time.sleep(.8); shot("05-agenda", (460, 0, 1460, 900))
js("send('org',{action:'toggle',ws:orgTasks.find(t=>/fence/.test(t.title)).ws,pos:orgTasks.find(t=>/fence/.test(t.title)).pos});0"); check("a task ticked here is done in the Org file", wait(lambda: "DONE Paint the fence" in open(HOME + "/org/house.org").read(), 12), open(HOME + "/org/house.org").read())
js("send('open','calendar');0"); time.sleep(1.2); check("the calendar shows the day", "Public holiday" in text(), text()); shot("05-calendar", (460, 0, 1460, 900))
js("send('join',{link:'https://meet.example.com/abc'});0"); check("a meeting link opens in the browser", wait(lambda: "open https://meet.example.com/abc" in launched(), 6), launched())

# ---- Done ----
js("send('open','done');0"); wait(lambda: page() == "done"); check("Done counts the commits", wait(lambda: "2 commits" in text() and "1 repo" in text(), 15), text()); time.sleep(1); shot("06-done", (460, 0, 1460, 900))

# ---- clipboard ----
subprocess.run(["wl-copy", "First note"]); time.sleep(.6); subprocess.run(["wl-copy", "Second <i>note</i>"]); time.sleep(.8)
check("copies appear in the history", go("clipboard", "clipboard") and wait(lambda: "First note" in text() and "Second <i>note</i>" in text(), 5), text()); shot("07-clipboard", (460, 0, 1460, 620))
js("document.querySelectorAll('.clipRow .clip')[1].click();0"); check("a click copies it again", wait(lambda: run("wl-paste", "-n").stdout == "First note", 5), run("wl-paste", "-n").stdout)

# ---- sound, brightness, network ----
vol = lambda: float(run("wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@").stdout.split()[1])
run("wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "0.40"); go("tray", "tray"); time.sleep(1.2); shot("08-tray", (460, 0, 1460, 620)); check("the battery shows", "73%" in text(), text()); check("the volume is the real one", js("document.querySelector('#trayVolume')?.value") == "40", text())
r = rect("#trayVolume"); r and fi.click(r[0] + r[2] * .3, r[1]); check("the slider sets it", wait(lambda: vol() > .7, 4), vol())
r = rect("#brightness"); r and fi.click(r[0] - r[2] * .3, r[1]); check("brightness goes to the screen", wait(lambda: fakes("brightness") and fakes("brightness")[-1]["brightness"] < 3000, 4), fakes("brightness")[-2:])
check("Wi-Fi names are plain text", press("Wi-Fi") and wait(lambda: 'Harbour Café <b>"1"</b>' in text() and "Attic" in text(), 6), text()); shot("08-wifi", (460, 0, 1460, 620))
js("netAction('netJoin',netState.wifi.rows.findIndex(r=>r.name==='Garden'));0"); time.sleep(.3); fi.type("plum tree 42"); fi.key(ENTER)
check("joining sends the password to NetworkManager", wait(lambda: any(r["join"] == "Garden" and r["psk"] == "plum tree 42" for r in fakes("join")), 5), fakes("join")); check("and shows it connected", wait(lambda: js("netState.wifi.rows.find(r=>r.on)?.name") == "Garden", 8), js("netState.wifi"))
leaked = [f for f in (OUT + "qs.log", *glob.glob(HOME + "/.local/state/**/*.json", recursive=True), *glob.glob("/tmp/run/quickshell/**/*.log", recursive=True)) if "plum tree" in open(f, errors="replace").read()]; check("the password is in no log or saved file", not leaked, leaked)
js("netAction('netBack');0"); time.sleep(.3); check("Bluetooth lists paired devices", press("Bluetooth") and wait(lambda: "Desk headphones" in text(), 5), text()); js("connect({do:'connect',id:netState.bluetooth.rows[0].id});0")
check("and connects them", wait(lambda: "Connected" in text() and fakes("connect"), 6), text()); press("Find new"); check("new devices show", wait(lambda: "Kitchen speaker" in text(), 5), text()); shot("08-bluetooth", (460, 0, 1460, 620))

# ---- what stays native ----
ipc("openSettings"); check("a native pane closes the web page", wait(lambda: page() == "idle")); time.sleep(1); shot("09-settings", (400, 0, 1520, 760)); fi.key(ESC); fi.click(300, 900); time.sleep(.6)
js("send('native','games');0"); time.sleep(1); shot("09-games", (400, 0, 1520, 760)); fi.click(300, 900); time.sleep(.5)
ipc("quiet"); check("quiet shows on the bar", wait(lambda: js("data.focus?.kind") == "quiet")); ipc("quiet"); ipc("privacy"); check("privacy hides the details", wait(lambda: js("data.private") is True) and go("inbox", "notifications") and "Lunch" not in text(), text()); shot("09-private", (460, 0, 1460, 400)); ipc("privacy")

# ---- what is kept ----
js("send('look',Object.keys(looks).find(l=>l!==look));send('save',[{kind:'task',title:'Buy paint',date:'%s'}]);0" % TODAY); time.sleep(1); go("idle"); kept = json.load(open(os.path.dirname(path) + "/web.json")); check("choices and tasks are saved", kept["entries"][0]["title"] == "Buy paint" and kept["prefs"], kept)
check("Weather asked nobody", not procs("weatherbridge.py") and kept["weather"] is False)
# A made-up forecast from this room; there is no network here.
js("send('open','weather');0"); check("opened, it asks for the city of the time zone", wait(lambda: "Lisbon" in text() and "21°" in text(), 12), text()); check("and only that", all("latitude=38.7" in l or "name=Lisbon" in l for l in weather_log), weather_log); shot("09-weather", (460, 0, 1460, 620))
js("send('capture');0"); check("Capture takes a screenshot", wait(lambda: "spectacle" in launched(), 6), launched()); time.sleep(2); fi.key(ESC); fi.key(ESC); time.sleep(1); check("and the bar comes back after it", wait(lambda: not state()["hidden"], 5))
marker = js("window.__old=1")
os.utime(PILL + "/Theme.qml"); put(PILL + "/Theme.qml", open(PILL + "/Theme.qml").read() + "\n"); check("a reload keeps one web pill", wait(lambda: state().get("ready") and js("window.__old??0") == 0, 25) and len(procs("tests/web/probe.py")) == 1, procs("tests/web/probe.py")); time.sleep(2); check("with the saved task", js("entries[0]?.title") == "Buy paint")

# ---- a film ----
other.terminate(); time.sleep(.5); other = desk("--full"); check("the bar hides over a fullscreen app", wait(lambda: state()["hidden"], 6)); shot("10-film", (460, 0, 1460, 120)); go("launcher", "launcher"); check("a shortcut still works there", page() == "launcher"); fi.key(ESC); fi.key(ESC); check("and it hides again", wait(lambda: state()["hidden"], 6)); other.terminate(); time.sleep(.6); check("it comes back", wait(lambda: not state()["hidden"], 6)); other = desk("--plain")

# ---- when it breaks ----
for i in range(3):
    was = procs("tests/web/probe.py"); was and os.kill(was[0], signal.SIGKILL); time.sleep(.5)
    if i < 2: check(f"a killed web pill is started again ({i + 1})", wait(lambda: state().get("ready") and procs("tests/web/probe.py") != was, 20))
time.sleep(3); check("after the third time the native bar is back", not procs("tests/web/probe.py")); shot("11-fallback", (460, 0, 1460, 300)); ipc("notifications"); time.sleep(.8); shot("11-native-inbox", (460, 0, 1460, 620))
os.killpg(shell.pid, signal.SIGTERM); time.sleep(1); check("nothing is left after quitting", not procs("probe.py") and not procs("init.qml"), procs("probe.py")); check("no warnings from WebPill.qml at the end", not bad(), bad()[:8]); finish()
