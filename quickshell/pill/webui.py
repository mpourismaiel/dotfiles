"""The shared Pill pages for Linux: assembly, bar positions and the message rules.

Reads ../pill-ui, the folder the Mac Pill draws from too, so there is one copy of
every page. webhost.py shows the result in a window. Nothing here needs GTK, and
../tests/test_web.py runs it on its own.
"""
import base64
import json
import os
import re

DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.realpath(__file__))), "pill-ui")

# Pages that Quickshell already has, better or with more in them. The shared page of
# that name is not shown here; opening it opens the native pane.
NATIVE_PAGES = {"finance", "emoji"}
# Every native pane or action a page may ask for. WebPill.qml knows the same names.
NATIVE = NATIVE_PAGES | {"games", "habits", "voice", "settings", "accounts", "keyboard", "disk", "updates",
                         "whiteboard", "capture", "launcher", "inbox", "network", "bluetooth", "battery", "audio", "clipboard", "trayIcons"}
HOST = {
    "platform": "linux", "camera": False, "regions": True, "calendarView": True,
    "off": ["mail", "clipPause", "clipPin", "clipPaste", "players", "focusModes", "routes"],
    "tools": ["Clocks", "Memos", "Devices"],
    # name, action, value and, when it is not the name, the icon
    "tiles": [["Calendar", "open", "calendar"], ["Agenda", "open", "agenda"], ["Done", "open", "done"], ["Clipboard", "open", "clipboard"],
              ["Weather", "open", "weather"], ["Clocks", "toolOpen", "Clocks"], ["Memos", "toolOpen", "Memos"], ["Devices", "toolOpen", "Devices"],
              ["Finance", "native", "finance"], ["Habits", "native", "habits"], ["Games", "native", "games"], ["Emoji", "native", "emoji"],
              ["Capture", "native", "capture"], ["Whiteboard", "native", "whiteboard", "Studio"], ["Voice", "native", "voice"], ["Disk", "native", "disk", "Storage"],
              ["Updates", "native", "updates"], ["Status icons", "native", "trayIcons", "Tray"], ["Settings", "native", "settings"], ["Appearance", "open", "appearance"]],
}
# GTK draws its scrollbar over the text. This one has a place of its own.
SCROLLBAR = ("::-webkit-scrollbar{width:9px;height:9px}::-webkit-scrollbar-thumb{background:color-mix(in srgb,currentColor 35%,transparent);"
             "border-radius:5px;border:2px solid transparent;background-clip:padding-box}")
# No page may load, send or run anything that did not come with it.
POLICY = ("default-src 'none'; script-src 'nonce-{nonce}'; style-src 'unsafe-inline'; img-src data: blob:; font-src data:; "
          "connect-src 'none'; base-uri 'none'; form-action 'none'; frame-src 'none'; object-src 'none'")


class Ui:
    def __init__(self, folder=DIR):
        self.dir = folder
        ui = json.loads(self.read("ui.json"))
        themes = self.read("themes.js")
        self.scripts, self.part, self.style_names = ui["scripts"], ui["part"], ui["styles"]
        self.sizes, self.hover, self.camera = ui["sizes"], ui["hover"], ui["camera"]
        self.sizes["menu"][1] += 74 * ((len(HOST["tiles"]) + 3) // 4 - 6)  # The Mac's menu has six rows.
        self.bars = json.loads(re.search(r"\nconst bars=(\{[\s\S]*?\n\})", themes)[1])
        self.object_looks = json.loads(re.search(r"\nconst objectLooks=(\{[^}]*\})", themes)[1])
        self.worlds = set(json.loads(re.search(r"\nconst worldLooks=(\[.*?\])", themes)[1]))
        self.stage = int(re.search(r"\nconst stageHeight=(\d+)", themes)[1])
        self.look_names = dict(re.findall(r'^  (\w+):\["([^"]+)"', re.search(r"\nconst looks = \{([\s\S]*?)\n\}", themes)[1], re.M))
        self.looks = set(self.look_names)
        self.themes = {"own", "auto", "sky"} | set(re.findall(r"^  (\w+): \[", re.search(r"const palettes = \{([\s\S]*?)\n\}", themes)[1], re.M))

    def read(self, name):
        with open(os.path.join(self.dir, name), encoding="utf8") as f:
            return f.read()

    def font(self, match):
        with open(os.path.join(self.dir, "fonts", match[1]), "rb") as f:
            return "data:font/woff2;base64," + base64.b64encode(f.read()).decode()

    def styles(self):
        css = "\n".join([*(self.read(n + ".css") for n in self.style_names), SCROLLBAR])
        return re.sub(r"@([\w-]+\.woff2)", self.font, css)

    def page(self, look, nonce, host=HOST):
        """The whole page as one string, as ui.lua makes it on a Mac, plus a policy."""
        body = []
        for name in self.scripts:
            text = self.read(name + ".js")
            if name in self.part:
                start, end = self.part[name]
                text = text[text.index(start):text.index(end)]
            body.append(text)
        look = look if look in self.looks else "editorial"
        return ('<!doctype html><html lang="en" data-theme="' + look + '"><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="'
                + POLICY.format(nonce=nonce) + '"><title>Pill</title><style>' + self.styles() + '</style><main></main><script nonce="' + nonce + '">const HOST='
                + json.dumps(host).replace("<", "\\u003c") + ";\n" + "\n".join(body) + '\nsend("ready");send("weather",zoneName());</script>')

    def geometry(self, page, bar, look, screen, height, camera, fit=None):
        """Where the bar and the page go: the sums of geometry in ui.lua. fit is the size that the
        page itself asked for, and room in the answer the most it may have."""
        w, h = self.sizes[page]
        sw, sh = screen
        if page not in ("idle", "home") and look in self.worlds:
            h += self.stage
        if page == "home" and look == "classic":
            w, h = 760, 248
        rest = page == "idle"
        if bar == "original":
            room = {"w": min(sw, w + 68) - 68, "h": min(sh, h)}
            if fit:
                w, h = min(room["w"], fit["w"]), min(room["h"], fit["h"])
            return {"mode": "dashboard", "shift": 0, "width": min(sw, (camera + 176 if rest else w) + (24 if rest else 68)), "height": height if rest else min(sh, h), "room": room}
        shape = self.bars[bar]
        labels, most = sw >= 1180, min(sw, w)
        panel = {"w": min(most, fit["w"]) if fit else most}
        kind = "closed" if rest else "open" if page == "home" else "page"
        # Without a camera some bars need another form, and none is beside anything.
        form = camera == 0 and shape.get("bare", {}).get(kind) or shape[kind]
        reach = form[0] if labels or rest else shape.get("short") or form[0]
        if shape.get("scale") and rest:
            reach = reach * height / 37
        right = bool(shape.get("right")) and camera > 0
        dw = sw if reach == "screen" else panel["w"] if reach == "panel" else min(sw, camera + reach * (1 if shape.get("right") else 2))
        dh = height if form[1] == 0 else height - form[1] if form[1] < 0 else height + 2 if 30 < form[1] < height else form[1]
        left = -camera / 2 if right else -dw / 2
        gap = shape.get("gap", 0)
        room = {"w": most, "h": min(sh - dh - 12, h)}
        panel["h"] = min(room["h"], fit["h"]) if fit else room["h"]
        shift = 0
        if page in ("idle", "home"):
            width, high, shift = dw, dh, left + dw / 2
        else:
            width, high = min(sw, max(2 * (dw - camera / 2) if right else dw, panel["w"])), dh + gap + panel["h"]
        return {"mode": "capsules", "shift": shift, "width": width, "height": high, "panel": panel, "room": room,
                "dock": {"h": dh, "camera": camera, "labels": labels, "w": dw, "left": left, "gap": gap, "x": width / 2 - shift + left}}


class Picked:
    """Which theme and bars are picked, with the rules of bars.lua on a Mac."""

    def __init__(self, ui, saved):
        self.ui = ui
        self.look = saved.get("look") if saved.get("look") in ui.looks else "editorial"
        self.theme = saved.get("theme") if saved.get("theme") in ui.themes else "own"
        before = saved.get("before")
        self.before = before if isinstance(before, str) and len(before) < 40 else None
        self.open = self.open_name(saved.get("open")) or "capsules"
        self.closed = self.bar_name(saved.get("closed")) or self.open

    def bar_name(self, name):
        return name if isinstance(name, str) and name in self.ui.bars else None

    def open_name(self, name):
        return name if self.bar_name(name) and (name == "original" or "open" in self.ui.bars[name]) else None

    def own_bar(self, look):
        return "original" if look == "classic" else self.ui.object_looks.get(look)

    def saved(self):
        return {k: getattr(self, k) for k in ("look", "theme", "open", "closed", "before")}

    def act(self, action, value):
        """True when the action is one of these and its value is good."""
        if action == "look" and value in self.ui.looks:
            own, mine = self.own_bar(value), self.own_bar(self.look)
            if own:
                self.before = self.before or self.open + " " + self.closed
                self.open = self.closed = own
            elif mine and self.before:
                before = (self.before.split() + [""])[:2]
                if self.open == mine:
                    self.open = self.open_name(before[0]) or "capsules"
                if self.closed == mine:
                    self.closed = self.bar_name(before[1]) or self.open
                self.before = None
            self.look, self.theme = value, "own"
        elif action == "layout" and self.bar_name(value):
            self.open = self.open_name(value) or self.open
            self.closed = self.open
        elif action == "openBar" and self.open_name(value):
            self.open = value
        elif action == "closedBar" and self.bar_name(value):
            self.closed = value
        elif action == "theme" and value in self.ui.themes:
            self.theme = value
        else:
            return False
        return True


# ---- what a page may say ----
# One rule for each action. A message that fits no rule is dropped, so a page can ask
# for nothing else, whatever is on it. Quickshell gets the cleaned value.
def text(limit, empty=False):
    return lambda v: v if isinstance(v, str) and len(v) <= limit and (empty or v) and "\0" not in v else None


def number(low, high, whole=True):
    def check(v):
        if isinstance(v, bool) or not isinstance(v, (int, float)) or not low <= v <= high:
            return None
        return int(v) if whole and v == int(v) else None if whole else v
    return check


def one_of(*names):
    return lambda v: v if isinstance(v, str) and v in names else None


def nothing(v):
    return True


def yes_no(v):
    return v if isinstance(v, bool) else None


def many(rule, limit, least=0):
    def check(v):
        if not isinstance(v, list) or not least <= len(v) <= limit:
            return None
        rows = [rule(x) for x in v]
        return None if any(x is None for x in rows) else rows
    return check


def fields(needed, optional=None):
    """An object with these keys. Other keys are left out."""
    def check(v):
        if not isinstance(v, dict):
            return None
        out = {}
        for key, rule in needed.items():
            out[key] = rule(v.get(key))
            if out[key] is None:
                return None
        for key, rule in (optional or {}).items():
            if v.get(key) is not None:
                out[key] = rule(v[key])
                if out[key] is None:
                    return None
        return out
    return check


def web_link(v):
    ok = isinstance(v, str) and len(v) < 4000 and re.fullmatch(r"https://[A-Za-z0-9.-]+(:\d+)?([/?#][^\s\"'<>\\\x00-\x1f]*)?", v)
    return v if ok else None


def stored(limit):
    """Something of the page's own to keep, such as memos: plain JSON up to a size."""
    return lambda v: v if isinstance(v, (dict, list)) and len(json.dumps(v)) <= limit else None


def either(*rules):
    def check(v):
        return next((r for r in (rule(v) for rule in rules) if r is not None), None)
    return check


ID = number(0, 2**53)
DAY = lambda v: v if isinstance(v, str) and re.fullmatch(r"\d{4}-\d\d-\d\d", v) else None  # noqa: E731
IDS = fields({"ids": many(either(ID, text(40)), 500)})
ACTIONS = {
    # for webhost.py itself
    "ready": nothing, "region": many(many(number(-10000, 20000), 4, 4), 12), "hang": fields({"h": number(0, 200)}), "fit": fields({"w": number(100, 20000), "h": number(60, 20000)}), "surface": nothing, "used": text(20),
    "open": text(20), "look": text(20), "layout": text(20), "openBar": text(20), "closedBar": text(20), "theme": text(20), "pin": nothing,
    "launcherIcons": many(text(300), 100), "viewed": text(40),
    "suggest": fields({"do": one_of("on", "off", "try", "no", "undo")}, {"id": text(80)}),
    # for Quickshell
    "native": one_of(*sorted(NATIVE)), "spotlight": nothing, "capture": nothing, "presentation": nothing, "accounts": nothing,
    "weather": text(80), "findCity": text(60), "city": either(number(1, 6), lambda v: int(v) if v in list("123456") else None, one_of("auto")), "forecast": nothing,
    "sync": one_of("calendar", "refresh"), "calendarView": fields({"day": DAY, "from": DAY, "to": DAY}),
    "org": fields({"action": one_of("open", "toggle"), "ws": text(200), "pos": ID}),
    "join": fields({"link": web_link}),
    "space": number(1, 100), "window": either(ID, lambda v: int(v) if isinstance(v, str) and v.isdecimal() and len(v) < 16 else None),
    "windowAction": fields({"id": ID, "verb": one_of("minimize", "maximize", "move")}, {"destination": number(0, 100)}),
    "launch": number(1, 200), "launchPath": text(300),
    "favorite": fields({"id": text(300), "on": yes_no}), "pinApp": fields({"id": text(300), "on": yes_no}),
    "favoriteMove": fields({"id": text(300), "by": number(-10000, 10000)}), "appAction": fields({"id": text(300), "action": text(300)}),
    "quick": one_of("sound", "wifi", "bluetooth", "battery"), "volume": number(-100, 100),
    "settings": one_of("wifi", "bluetooth", "battery", "sound"),
    "connect": fields({"do": one_of("wifi", "bluetooth", "wifiPower", "bluetoothPower", "leave", "join", "nearby", "connect", "disconnect", "pair")},
                      {"on": yes_no, "name": text(200), "id": text(200), "password": text(128)}),
    "utility": one_of("Devices"), "audioDevice": fields({"id": ID}, {"mute": yes_no}), "brightness": number(0, 1, False), "media": number(0, 3),
    "focusMode": fields({"kind": one_of("quiet", "off")}, {"minutes": number(0, 600)}),
    "clip": fields({"do": one_of("copy", "delete", "clear")}, {"id": text(40)}), "textCopy": text(200000),
    "dismiss": either(IDS, fields({"scope": one_of("All")})), "saveAlert": IDS, "forgetAlert": IDS, "openAlert": IDS,
    "summary": fields({"period": one_of("Week", "Month", "Quarter", "Year", "All time")}, {"force": yes_no}),
    "save": stored(2_000_000), "journal": stored(4_000_000),
}
CONTROL = either(number(0, 100), one_of("mute", "on", "off"))


def allowed(message):
    """(action, value, control) for a message that a page may send, or None."""
    if not isinstance(message, dict) or not isinstance(message.get("action"), str) or message["action"] not in ACTIONS:
        return None
    action = message["action"]
    value = ACTIONS[action](message.get("value"))
    if value is None:
        return None
    if action == "save" and not isinstance(value, list) or action == "journal" and not isinstance(value, dict):
        return None
    control = message.get("control")
    if control is not None:
        control = CONTROL(control)
        if action != "quick" or control is None:
            return None
    return action, value, control


# The functions of the page that Quickshell may call, each with one JSON value.
CALLS = {"accountUpdate", "orgUpdate", "quickStatus", "utilityUpdate", "netUpdate", "report", "pullReport", "historyRows", "launcherApps", "launcherArt", "launcherSaved",
         "weatherUpdate", "weatherChoices", "paintBattery", "updateAlerts", "focusTick", "openTool", "openShelf"}
