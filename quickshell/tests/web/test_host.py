#!/usr/bin/env python3
"""The web host alone in a private KWin: window, pointer, keyboard, crashes, limits."""
import signal
from kwin import *
fi = FakeInput(); fi.move(300, 900); other = desk("--full"); p = Pill()
clicks = lambda: [r["click"] for r in rows(OUT + "desk.log") if "click" in r]
keys = lambda: [r["key"] for r in rows(OUT + "desk.log") if "key" in r]
s = state(); check("the bar is up, at rest", s["page"] == "idle" and s["surface"] == 34, s)
check("only the bar takes the pointer", len(s["rects"]) == 1 and s["rects"][0][3] <= 36 and s["rects"][0][2] < 700, s["rects"])
shot("rest", (460, 0, 1460, 120)); x, y, w, h = s["rects"][0]
fi.click(x - 60, 12); fi.click(960, 60); check("clicks beside and below the bar reach the app", len(clicks()) == 2, clicks())
fi.key(KEYS["a"]); check("the app has the keyboard at rest", keys() == ["a"])
fi.move(960, 14, 6); check("hover opens the dashboard", wait(lambda: state()["page"] == "home")); fi.key(KEYS["b"])
check("hover leaves the keyboard with the app", keys() == ["a", "b"], keys()); shot("home", (460, 0, 1460, 300))
fi.move(960, 700, 6); check("leaving folds it", wait(lambda: state()["page"] == "idle")); time.sleep(.7); check("the window is small again", state()["surface"] == 34)
p.show("launcher"); check("a page asked for takes the keyboard", state()["active"]); p.send(call="launcherApps", data=[{"name": "Files", "path": "a.desktop"}, {"name": "Terminal", "path": "b.desktop"}]); p.send(apps={"a.desktop": "system-file-manager", "b.desktop": "utilities-terminal"})
time.sleep(.3); fi.type("fil"); time.sleep(.3); shot("launcher", (460, 0, 1460, 560)); fi.key(ENTER); check("Return launches the match", wait(lambda: p.got("action", action="launchPath", value="a.desktop")), p.said[-3:])
fi.key(ESC); fi.key(ESC); check("Escape closes and frees the keyboard", wait(lambda: state()["page"] == "idle" and p.got("released")))
p.show("calendar"); before = len(clicks()); fi.click(300, 900); check("a click in the app closes the page and lands", wait(lambda: state()["page"] == "idle") and len(clicks()) == before + 1)
p.send(toggle="clock"); wait(lambda: state()["page"] == "clock"); p.send(toggle="clock"); check("the same shortcut closes it", wait(lambda: state()["page"] == "idle"))
# What the page may not do.
time.sleep(.3); n = len(p.said)
js("for(const m of [{action:'nope'},{action:'launch',value:'x'},{action:'connect',value:{do:'run',id:'x'}},{action:'join',value:{link:'file:///etc/passwd'}},{action:'native',value:'shell'},7,null])webkit.messageHandlers.pill.postMessage(m);0")
time.sleep(.3); check("messages outside the list are dropped", len(p.said) == n, p.said[n:])
js("location.href='https://example.com/';0"); time.sleep(.5); check("the page cannot go anywhere", js("location.href") == "about:blank")
check("no window can open", js("window.open('https://example.com/')===null"))
js("window.__f='';fetch('https://example.com/').catch(()=>window.__f='no');const t=document.createElement('script');t.textContent='window.__x=1';document.body.append(t);document.body.insertAdjacentHTML('beforeend','<img src=x onerror=window.__x=2>');0")
time.sleep(.5); check("no fetch and no added script", js("[window.__f,window.__x??0]") == ["no", 0], js("[window.__f,window.__x??0]"))
tree = subprocess.run(["ps", "-eo", "args"], capture_output=True, text=True).stdout; check("WebKit runs in its sandbox", "bwrap" in tree and "WebKitWebProcess" in tree)
# Hidden, as when a film is full screen.
p.send(hide=True); time.sleep(.5); shot("hidden", (460, 0, 1460, 120)); fi.click(960, 12); check("hidden, it lets clicks through", clicks()[-1][1] == 12, clicks()[-1]); fi.move(300, 900)
p.send(hide=False); time.sleep(.6); fi.move(960, 14, 6); check("it works again after hiding", wait(lambda: state()["page"] == "home")); fi.move(300, 900); time.sleep(1.2)
# Crashes.
for i in range(3):
    ups = len(p.got("up")); ask({"stop": 1}); check(f"a stopped page comes back ({i + 1})", wait(lambda: len(p.got("up")) > ups, 15)); time.sleep(.3)
fi.move(960, 14, 6); check("the pointer works after that", wait(lambda: state()["page"] == "home")); check("nothing unexpected on stderr", "Traceback" not in open(OUT + "host.err").read())

try: ask({"stop": 1})
except (OSError, ValueError): pass  # It may end before it answers.
check("after too many it gives up with 3", p.p.wait(10) == 3)
q = Pill(probe=False); q.p.stdin.close(); check("it ends when Quickshell is gone", q.p.wait(5) == 0); other.terminate(); finish()
