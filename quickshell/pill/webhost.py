#!/usr/bin/env python3
"""Shows the shared Pill pages (../pill-ui) in a layer-shell window with WebKitGTK.

WebPill.qml starts this for `run-pill.sh --web` and stays in charge: it owns the
notifications, the data and every action. This process only draws, opens and closes
pages, and passes on what was asked. It talks one JSON object per line.

stdin   {"start": {prefs}, "screen": {name,x,y,width,height}, "record": folder}   always first
        {"set": {key: value}}      data for the pages, merged with what is there
        {"call": name, "data": x}  one of webui.CALLS
        {"show": page} {"toggle": page}, with "keys": false to leave the keyboard alone
        {"suggest": {"on", "here", "blocked"}}  the usage record is on, someone is there, no card now
        {"answer": "shown"|"closed"|"try"|"no"}  what happened to the card of a suggestion
        {"still": true|false}      less motion, also when the desktop has it on
        {"screen": {...}} {"hide": true|false} {"apps": {path: icon}} {"quit": true}
stdout  {"event": "up", "bar": h} {"event": "page", "page": p, "bottom": y} {"event": "prefs", ...}
        {"event": "action", "action": a, "value": v, "control": c}
        {"event": "used", "action": a, "value": v}  this process did it itself; for the usage record
        {"event": "ask", "title": t, "why": w} {"event": "asked"}   show the card of a suggestion, take it down
        {"event": "released"}      the keyboard is free again, nobody has it
        {"event": "gone", "why": w}  the page's process stopped; it is loaded again
exit    0 stdin closed or quit · 3 the page keeps stopping · 4 WebKitGTK is missing
"""
import base64
import json
import os
import secrets
import subprocess
import sys
import threading
import time

import suggest
import webui

try:
    import cairo
    import gi
    gi.require_version("Gtk", "3.0")
    gi.require_version("Gdk", "3.0")
    gi.require_version("WebKit2", "4.1")
    gi.require_version("GtkLayerShell", "0.1")
    from gi.repository import Gdk, GdkPixbuf, GLib, Gtk, GtkLayerShell, WebKit2
except (ImportError, ValueError) as error:
    print(f"webhost: {error}", file=sys.stderr)
    sys.exit(4)

BAR = 34            # the bar's height at rest without a camera
MARGIN = 24         # room under a page for its shadow
FOLD_MS = 530       # the longest closing animation
MEMORY_MB = 250     # WebKit starts to free memory from here on
STUCK_S = 10        # a page that answers nothing for this long is loaded again
CRASHES, WITHIN_S = 3, 60
LOOK_S = 15         # seconds between two looks for a suggestion and the part of the day
NO_PIN = ("original", "fan")
MAX_LINE = 32 << 20
KEPT = {"save": "entries", "journal": "journal"}  # what a page changes itself, by action


def say(event, **more):
    try:
        sys.stdout.write(json.dumps({"event": event, **more}) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        os._exit(0)


class Pictures:
    """Icon names and image files as small data addresses, the only pictures a page may show."""

    def __init__(self):
        self.theme, self.kept = Gtk.IconTheme.get_default(), {}
        self.theme.connect("changed", lambda *_: self.kept.clear())

    def get(self, name, width=64, height=64):
        if not isinstance(name, str) or not name or len(name) > 4000:
            return ""
        name = name.removeprefix("file://")
        key = (name, width, height)
        if key not in self.kept:
            if len(self.kept) > 400:
                self.kept.clear()
            self.kept[key] = self.read(*key)
        return self.kept[key]

    def read(self, name, width, height):
        try:
            if name.startswith("/"):
                if os.path.getsize(name) > 40 << 20:
                    return ""
                _, w, h = GdkPixbuf.Pixbuf.get_file_info(name)
                if w and w <= width and h <= height:
                    image = GdkPixbuf.Pixbuf.new_from_file(name)
                else:
                    image = GdkPixbuf.Pixbuf.new_from_file_at_scale(name, width, height, True)
            else:
                image = self.theme.load_icon(name, width, Gtk.IconLookupFlags.FORCE_SIZE)
            ok, data = image.save_to_bufferv("png", [], [])
            return "data:image/png;base64," + base64.b64encode(data).decode() if ok else ""
        except (GLib.Error, OSError, AttributeError):
            return ""


class Host:
    def __init__(self, start):
        self.ui = webui.Ui()
        prefs = start.get("start") or {}
        self.picked, self.pinned = webui.Picked(self.ui, prefs), prefs.get("pinned") is True
        self.pictures, self.apps, self.state = Pictures(), {}, {}
        self.folder = start.get("record")
        self.suggest = suggest.Suggest(self, prefs.get("suggest"))
        self.page, self.ready, self.hidden, self.inside = "idle", False, False, False
        self.hovering = self.stay = self.stilled = False
        self.pointer = self.rested = self.bridge = None  # where it is, where it lies still, the gap it lies in
        self.hang, self.surface, self.crashed = 0, 0, []
        self.fit = None  # the size that Windows asked for, kept for the next time it opens
        self.timers, self.told = {}, None
        self.window()
        self.screen(start.get("screen"))
        self.size(BAR)
        self.win.show_all()
        self.region([])
        self.load()
        GLib.timeout_add_seconds(LOOK_S, self.look)

    # ---- the window ----
    def window(self):
        w = self.win = Gtk.Window(type=Gtk.WindowType.TOPLEVEL, title="Pill")
        w.set_app_paintable(True)
        w.set_decorated(False)
        w.set_visual(w.get_screen().get_rgba_visual() or w.get_screen().get_system_visual())
        w.connect("draw", self.clear)
        layer = GtkLayerShell
        layer.init_for_window(w)
        layer.set_namespace(w, "quickshell-pill-web")
        layer.set_layer(w, layer.Layer.OVERLAY)
        for edge in (layer.Edge.TOP, layer.Edge.LEFT, layer.Edge.RIGHT):
            layer.set_anchor(w, edge, True)
        layer.set_exclusive_zone(w, -1)
        layer.set_keyboard_mode(w, layer.KeyboardMode.NONE)
        w.connect("enter-notify-event", self.enter)
        w.connect("leave-notify-event", self.leave)
        w.connect("focus-out-event", self.blur)
        # The compositor closes the window with its monitor. Keep it for the next one.
        w.connect("delete-event", lambda *_: True)
        self.display = Gdk.Display.get_default()
        self.display.connect("monitor-removed", lambda *_: self.after("screen", 300, self.place))
        self.display.connect("monitor-added", lambda *_: self.after("screen", 300, self.place))
        self.wanted = self.monitor = None

    @staticmethod
    def clear(_, context):
        context.set_operator(cairo.OPERATOR_SOURCE)
        context.set_source_rgba(0, 0, 0, 0)
        context.paint()
        context.set_operator(cairo.OPERATOR_OVER)
        return False

    def screen(self, wanted):
        if isinstance(wanted, dict):
            self.wanted = wanted
        self.place()

    def place(self):
        """Put the window on the monitor at the place that Quickshell gave."""
        found = [self.display.get_monitor(i) for i in range(self.display.get_n_monitors())]
        if not found:
            return
        want = self.wanted or {}

        def far(m):
            g = m.get_geometry()
            return abs(g.x - want.get("x", 0)) + abs(g.y - want.get("y", 0))
        monitor = min(found, key=far)
        g = monitor.get_geometry()
        self.area = (g.width, g.height)
        if monitor is not self.monitor:
            moved, self.monitor = self.monitor is not None, monitor
            GtkLayerShell.set_monitor(self.win, monitor)
            if moved and not self.hidden:  # A new surface: the old one may be gone with its monitor.
                self.win.hide()
                self.win.show_all()
        if self.surface:
            self.show(self.page)

    def size(self, height):
        self.surface = height
        self.win.set_size_request(-1, height)
        self.win.resize(self.area[0], height)

    def region(self, rects):
        self.rects = rects
        self.shape()

    def shape(self):
        """Take the pointer in these places only. It may already lie where a gap opened under
        it: that gap counts until it moves, or the bar would close and open for ever."""
        self.bridge, self.shaped = self.gap(), time.monotonic()
        rects = self.limit(self.rects) + ([self.bridge] if self.bridge else [])
        if self.win.get_window():
            # An empty region would mean the whole window to GTK, so take one pixel's worth of nothing.
            shape = cairo.Region([cairo.RectangleInt(*r) for r in rects] or [cairo.RectangleInt(-1, -1, 1, 1)])
            self.win.input_shape_combine_region(shape)
            self.win.queue_draw()  # It goes out with the next picture. Without one the old region would stay.

    def limit(self, rects):
        """No more than the bar while no page is open. The page's script can be busy for a second
        and send late, and until then the place of a closed page would swallow every click."""
        if self.page not in ("idle", "home"):
            return rects
        g = self.geometry()[1]
        wide = g["dock"]["w"] + 80 if g.get("dock") else g["width"]  # The words of a bar may need a little more.
        x = g["dock"]["x"] - 40 if g.get("dock") else (self.area[0] - wide) / 2
        out = []
        for r in rects:
            left, right = max(r[0], int(x)), min(r[0] + r[2], int(x + wide))
            high = min(r[1] + r[3], int(g["height"])) - r[1]
            if right > left and high > 0:
                out.append([left, r[1], right - left, high])
        return out

    def gap(self):
        if not (self.pointer and self.inside and self.page == "home" and not self.stay):
            return None
        x, y = self.pointer
        rects = self.limit(self.rects)
        if any(r[0] <= x < r[0] + r[2] and r[1] <= y < r[1] + r[3] for r in rects):
            return None
        left = [r for r in rects if r[0] + r[2] <= x and y < r[1] + r[3]]
        right = [r for r in rects if r[0] > x and y < r[1] + r[3]]
        if not left or not right:
            return None
        start, end = max(r[0] + r[2] for r in left), min(r[0] for r in right)
        return [start, 0, end - start, min(left[0][1] + left[0][3], right[0][1] + right[0][3])]

    def keys(self, on):
        mode = GtkLayerShell.KeyboardMode
        GtkLayerShell.set_keyboard_mode(self.win, mode.ON_DEMAND if on else mode.NONE)

    def after(self, name, ms, work):
        """One timer for each name; a new one replaces it."""
        self.stop(name)

        def run():
            self.timers.pop(name, None)
            work()
            return False
        self.timers[name] = GLib.timeout_add(ms, run)

    def stop(self, name):
        if name in self.timers:
            GLib.source_remove(self.timers.pop(name))

    # ---- the page ----
    def load(self):
        """A new web view with nothing kept on disk, sandboxed, that can go nowhere."""
        self.ready = False
        self.edits = dict.fromkeys(KEPT, 0)  # how many this page sent, see update in pill.js
        old = getattr(self, "view", None)
        if old:
            self.win.remove(old)
            old.destroy()
        else:
            pressure = WebKit2.MemoryPressureSettings()
            pressure.set_memory_limit(MEMORY_MB)
            pressure.set_kill_threshold(0)
            pressure.set_poll_interval(5)
            store = WebKit2.WebsiteDataManager.new_ephemeral()
            self.context = WebKit2.WebContext(website_data_manager=store, memory_pressure_settings=pressure)
            self.context.set_sandbox_enabled(True)
            self.context.set_cache_model(WebKit2.CacheModel.DOCUMENT_VIEWER)
            self.context.connect("download-started", lambda _, d: d.cancel())
        messages = WebKit2.UserContentManager()
        messages.register_script_message_handler("pill")
        messages.connect("script-message-received::pill", self.message)
        settings = WebKit2.Settings()
        for name, value in {
                "enable-developer-extras": False, "enable-page-cache": False, "enable-html5-local-storage": False,
                "enable-html5-database": False, "enable-media": False, "enable-webrtc": False, "enable-webaudio": False,
                "enable-back-forward-navigation-gestures": False, "javascript-can-open-windows-automatically": False,
                "javascript-can-access-clipboard": False, "allow-file-access-from-file-urls": False,
                "allow-universal-access-from-file-urls": False,
                "hardware-acceleration-policy": WebKit2.HardwareAccelerationPolicy.ALWAYS}.items():
            settings.set_property(name, value)
        view = self.view = WebKit2.WebView(web_context=self.context, user_content_manager=messages, settings=settings)
        view.set_background_color(Gdk.RGBA(0, 0, 0, 0))
        view.connect("context-menu", lambda *_: True)
        view.connect("create", lambda *_: None)
        view.connect("permission-request", lambda _, ask: (ask.deny(), True)[1])
        view.connect("decide-policy", self.policy)
        view.connect("web-process-terminated", self.crash)
        view.connect("notify::is-web-process-responsive", self.answers)
        # GTK keeps a tooltip up after the page replaced the button under it.
        view.connect("notify::has-tooltip", lambda v, _: v.get_has_tooltip() and v.set_has_tooltip(False))
        view.connect("motion-notify-event", self.moved)
        view.connect("button-press-event", lambda *_: (self.page != "idle" and self.keys(True), False)[1])
        self.loading = True
        self.win.add(view)
        if not self.hidden:
            view.show()
        view.grab_focus()  # The window has the keyboard only while a page is open; the view gets it then.
        view.load_html(self.ui.page(self.picked.look, secrets.token_urlsafe(18)), "about:blank")

    def policy(self, _, decision, kind):
        if kind == WebKit2.PolicyDecisionType.RESPONSE:
            return False
        address = decision.get_navigation_action().get_request().get_uri()
        if kind == WebKit2.PolicyDecisionType.NAVIGATION_ACTION and self.loading and address == "about:blank":
            self.loading = False
            return False
        decision.ignore()
        return True

    def crash(self, _, reason):
        now = time.monotonic()
        self.crashed = [t for t in self.crashed if now - t < WITHIN_S] + [now]
        self.ready, self.page, self.hang, self.told = False, "idle", 0, None
        self.keys(False)
        self.region([])
        say("gone", why=reason.value_nick)
        if len(self.crashed) > CRASHES:
            sys.stdout.flush()
            os._exit(3)
        self.after("load", 300 * len(self.crashed), self.load)

    def answers(self, view, _):
        if view.get_is_web_process_responsive():
            self.stop("stuck")
        else:
            self.after("stuck", STUCK_S * 1000, view.terminate_web_process)

    def call(self, name, data):
        if self.ready:
            self.view.evaluate_javascript(f"{name}({json.dumps(data)})", -1, None, None, None, None)

    # ---- pages ----
    def geometry(self, fit=None):
        rest = self.page == "idle"
        bar = self.picked.closed if rest else self.picked.open
        return bar, self.across(self.ui.geometry(self.page, bar, self.picked.look, self.area, BAR, 0, fit))

    def fitted(self):
        """The same with the size that the page asked for. The window keeps room for the largest
        page, so it never has to change under one that grows; the clicks beside it pass anyway."""
        return self.geometry(self.fit if self.page == "windows" else None)

    def across(self, g):
        """This window is as wide as the screen, so the bar's left edge counts from there."""
        if g.get("dock"):
            g["dock"]["x"] = self.area[0] / 2 + g["dock"]["left"]
        return g

    def show(self, name, keys=True):
        if name not in self.ui.sizes:
            return
        if name == "idle" and self.pinned and self.picked.open not in NO_PIN:
            name = "home"
        old, self.page = self.page, name
        # A bar that a click or a shortcut opened stays. One that opened under the pointer, or
        # that a page left behind, folds when the pointer leaves it.
        if old == "idle":
            self.stay = name == "home" and not self.hovering
        _, g = self.geometry()
        self.shape()
        self.grow(int(g["height"]) + (self.hang if name == "idle" else MARGIN))
        # KWin gives an ON_DEMAND surface the keyboard at once, so a hover must not ask for it.
        had = self.win.is_active()
        self.keys(name != "idle" and keys and not self.hovering and not (name == "home" and self.pinned and old == "idle"))
        self.tell(int(self.fitted()[1]["height"]))
        if old != name and name == "idle" and had:
            self.after("released", 60, lambda: self.page == "idle" and say("released"))
        self.refresh()

    def tell(self, height):
        """Say which page is up and where it ends, when that changed."""
        now = (self.page, height + (self.hang if self.page == "idle" else 0))
        if now != self.told:
            self.told = now
            say("page", page=now[0], bottom=now[1])

    def grow(self, need):
        """Room for the page now, and give it back when the closing animation is over."""
        self.stop("fold")
        if need >= self.surface:
            self.size(need)
        else:
            self.after("fold", FOLD_MS, lambda: self.size(need))

    def refresh(self):
        """Send the state once, however many changes there are in this turn."""
        if "refresh" not in self.timers:
            self.after("refresh", 0, self.update)

    def update(self):
        bar, g = self.fitted()
        s, p = self.state, self.picked
        self.call("update", {
            **s, "edits": self.edits, "page": self.page, "width": g["width"], "height": g["height"], "layout": g["mode"], "bar": bar,
            "dock": g.get("dock"), "panel": g.get("panel"), "room": g["room"], "look": p.look, "theme": p.theme, "openBar": p.open,
            "closedBar": p.closed, "pinned": self.pinned, "suggest": self.suggest.page(s.get("private") is True),
            "icons": [self.pictures.get(n) for n in s.get("icons") or []],
            "extras": [{**e, "icon": self.pictures.get(e.get("icon"))} for e in s.get("extras") or []],
            "alertIcons": {k: self.pictures.get(n) for k, n in (s.get("alertIcons") or {}).items()}})

    def message(self, _, result):
        try:
            said = json.loads(result.get_js_value().to_json(0))
            found = webui.allowed(said)
        except (ValueError, TypeError):
            return
        kept = isinstance(said, dict) and isinstance(said.get("action"), str) and said["action"] in KEPT
        if kept:  # Also when it is refused: the page then shows again what is saved.
            self.edits[said["action"]] += 1
            self.refresh()
        if not found:
            return
        action, value, control = found
        if kept:  # At once, so a page that opens now has it. Quickshell writes the file.
            self.state[KEPT[action]] = value
        if action == "ready":
            self.ready = True
            self.show(self.page)
            say("up", bar=BAR)
        elif action == "region":
            self.region(value)
        elif action == "fit":
            if self.page == "windows" and value != self.fit:
                self.fit = value
                self.tell(int(self.fitted()[1]["height"]))
                self.refresh()
        elif action == "hang":
            if value["h"] != self.hang:
                self.hang = value["h"]
                if self.page == "idle":
                    high = int(self.geometry()[1]["height"])
                    self.grow(high + self.hang)
                    self.tell(high)
        elif action == "open":
            if value in webui.NATIVE_PAGES:
                self.show("idle")
                say("action", action="native", value=value, control=None)
            else:
                self.show(value)
        elif action == "pin":
            self.pinned = not self.pinned
            self.stay = False
            self.prefs()
            say("used", action="pin", value=None)
        elif action == "launcherIcons":
            self.call("launcherArt", {p: self.pictures.get(self.apps[p]) for p in value if p in self.apps})
        elif action == "suggest":
            if not self.state.get("private"):
                self.suggest.act(value["do"], value.get("id"))
                say("used", action=action, value=value)
        elif action == "viewed":
            say("used", action=action, value=value)
        elif action == "used":
            say("used", action="tool", value=value)
        elif self.picked.act(action, value):
            self.prefs()
            say("used", action=action, value=value)
        elif action not in ("surface", "look", "layout", "openBar", "closedBar", "theme"):
            say("action", action=action, value=value, control=control)

    def prefs(self):
        self.changed(True)

    # ---- suggestions, see suggest.py ----
    def look(self):
        if self.ready:
            self.suggest.tick()
        return True

    def has(self):
        """What the finder compares the record with. One side has nothing left of the middle."""
        bars = {name: bar.get("name", name) for name, bar in self.ui.bars.items()}
        return {"tiles": webui.HOST["tiles"], "hide": self.state.get("hide"), "dock": self.picked.open not in ("original", "side"),
                "look": self.picked.look, "bar": self.picked.open, "looks": self.ui.look_names, "bars": bars}

    def find(self, state, done):
        """In a thread: the record can hold weeks, and the bar must not wait for it."""
        if not isinstance(self.folder, str):
            return

        def run():
            rows = None
            try:
                found = subprocess.run([sys.executable, "-I", "-B", os.path.join(webui.DIR, "suggestions.py"), "--folder", self.folder],
                                       input=json.dumps(state), capture_output=True, text=True, timeout=60)
                rows = json.loads(found.stdout) if found.returncode == 0 else None
            except (OSError, ValueError, subprocess.TimeoutExpired) as error:
                print(f"webhost: no search today: {type(error).__name__}", file=sys.stderr)
            GLib.idle_add(lambda: done(rows) and False)
        threading.Thread(target=run, daemon=True).start()

    def ask(self, title, why):
        say("ask", title=title, why=why)

    def unask(self):
        say("asked")

    def changed(self, keys=None):
        """Save and draw again. A change that no click on the page made leaves the keyboard alone."""
        say("prefs", **self.picked.saved(), pinned=self.pinned, suggest=self.suggest.kept)
        self.show(self.page, self.win.is_active() if keys is None else keys)

    # ---- pointer and keyboard ----
    def enter(self, _, event):
        self.inside, before, self.pointer = True, self.pointer, (event.x, event.y)
        # The bar just came or went under a pointer that lies still. Nobody asked for anything.
        if before and self.near(before) and time.monotonic() - self.shaped < .25:
            self.rested = before
        else:
            self.rested = None
            self.hover()

    def near(self, place):
        return abs(self.pointer[0] - place[0]) < 2 and abs(self.pointer[1] - place[1]) < 2

    def moved(self, _, event):
        self.pointer = (event.x, event.y)
        if self.rested and not self.near(self.rested):
            self.rested = None
            self.hover()
        if self.bridge and not self.bridge[0] <= event.x < self.bridge[0] + self.bridge[2]:
            self.shape()
        return False

    def hover(self):
        def go():
            if self.inside and self.page == "idle" and self.ready:
                self.hovering = True
                self.show("home")
                self.hovering = False
        self.after("hover", int(self.ui.hover["open"] * 1000), go)

    def leave(self, _, event):
        if event.detail == Gdk.NotifyType.INFERIOR:
            return
        self.inside = False
        if self.bridge:
            self.shape()

        def go():
            if not self.inside and self.page == "home" and not self.stay and not self.pinned:
                self.show("idle")
        self.after("hover", int(self.ui.hover["close"] * 1000), go)

    def blur(self, *_):
        """A click in another app takes the keyboard. That closes the page, and the click lands."""
        if self.page != "idle":
            self.show("idle")
            self.stop("released")

    # ---- what Quickshell says ----
    def line(self, said):
        if "screen" in said:
            self.screen(said["screen"])
        if isinstance(said.get("set"), dict):
            self.state.update(said["set"])
            self.refresh()
        if isinstance(said.get("apps"), dict):
            self.apps = said["apps"]
        if said.get("call") in webui.CALLS:
            data = said.get("data")
            if said["call"] == "historyRows":
                data = {**data, "rows": [{**r, "image": self.pictures.get(r["image"], 640, 360)} if r.get("image") else r for r in data["rows"]]}
            self.call(said["call"], data)
        if isinstance(said.get("suggest"), dict):
            self.suggest.hear(said["suggest"])
            self.refresh()
        if said.get("answer") in ("shown", "closed", "try", "no"):
            self.suggest.act(said["answer"])
        if isinstance(said.get("still"), bool):
            self.still(said["still"])
        if "hide" in said:
            self.hide(said["hide"] is True)
        page = said.get("toggle", said.get("show"))
        if isinstance(page, str) and not self.hidden:
            self.show("idle" if "toggle" in said and page == self.page else page, said.get("keys") is not False)
        if said.get("quit"):
            Gtk.main_quit()

    def still(self, on):
        """WebKit reads this setting as prefers-reduced-motion."""
        settings = Gtk.Settings.get_default()
        if on:
            settings.set_property("gtk-enable-animations", False)
        elif self.stilled:
            settings.reset_property("gtk-enable-animations")
        self.stilled = on

    def hide(self, on):
        if on == self.hidden:
            return
        self.hidden = on
        self.inside, self.pointer, self.rested = False, None, None
        self.stop("hover")
        if on:
            self.show("idle")
            self.win.hide()
        else:
            self.win.show_all()
            self.region(self.rects)


class Lines:
    """Whole lines from stdin without ever waiting in the GTK thread."""

    def __init__(self):
        self.rest, self.host = b"", None
        os.set_blocking(0, False)
        GLib.unix_fd_add_full(GLib.PRIORITY_DEFAULT, 0, GLib.IOCondition.IN | GLib.IOCondition.HUP | GLib.IOCondition.ERR, self.read)

    def read(self, *_):
        try:
            block = os.read(0, 1 << 20)
        except BlockingIOError:
            return True
        self.rest += block
        if not block or len(self.rest) > MAX_LINE:  # Quickshell is gone, so nothing may stay on screen.
            Gtk.main_quit()
            return False
        *lines, self.rest = self.rest.split(b"\n")
        for line in lines:
            try:
                said = json.loads(line)
                if self.host:
                    self.host.line(said)
                elif "start" in said:
                    self.host = Host(said)
            except (ValueError, TypeError, KeyError, AttributeError) as error:
                print(f"webhost: line not used: {type(error).__name__}", file=sys.stderr)
        return True


if __name__ == "__main__":
    GLib.set_prgname("pill-web")
    if not Gtk.init_check(None)[0] or not GtkLayerShell.is_supported():
        print("webhost: this needs a Wayland session with layer-shell", file=sys.stderr)
        sys.exit(4)
    lines = Lines()
    Gtk.main()
