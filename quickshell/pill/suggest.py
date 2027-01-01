"""Changes that fit how you work, for the web Pill: when to ask, and what an answer does.

The same rules as pill-mac/hammerspoon/suggest.lua, and the same finder and pages. webhost.py
runs it. Once a day, after 09:00, ../pill-ui/suggestions.py looks in the usage record. One
suggestion a day waits until someone is at the computer, then a card asks. It stays until it
is answered. Nothing changes before Try it. What was accepted is listed in
Appearance > For you, each with Undo.

kept, saved with the theme and the bars in web.json:
  off     suggestions are off. What was accepted stays
  found   {day, list} the last search        made   what was accepted, each one small step
  gone    ids that were refused or undone. They never come back
  card    {day, id, answered} the last card that was on the screen, or answer
  time    {key, back, set} the theme and bars before a part of the day began
No GTK here, so ../tests/test_suggest.py can run it with a pretend clock.
"""
import datetime
import os
import sys
import time

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.realpath(__file__)), "../pill-ui"))
import suggestions  # noqa: E402
import usage_report  # noqa: E402

PICKED = ("look", "theme", "open", "closed", "before")


class Suggest:
    """host has picked (webui.Picked), has() for the finder, find(state, done), which calls
    done with a list or None, ask(title, why), unask() and changed()."""

    def __init__(self, host, saved, clock=time.time):
        self.host, self.clock = host, clock
        self.kept = {"off": False, "found": {}, "made": [], "gone": [], "card": {}, "time": {}}
        if isinstance(saved, dict):
            self.kept.update({k: saved[k] for k, v in self.kept.items() if isinstance(saved.get(k), type(v))})
        self.kept["made"] = [c for c in self.kept["made"] if isinstance(c, dict) and isinstance(c.get("id"), str)]
        # What Quickshell says: the record is on, someone is there, a card must wait.
        self.record = self.here = False
        self.blocked = True
        self.up = self.taken = self.asked = False

    def now(self):
        return datetime.datetime.fromtimestamp(self.clock())

    def day(self):
        return str(usage_report.day(self.clock()))

    def on(self):
        return self.record and not self.kept["off"]

    def next(self):
        if not self.on() or self.kept["found"].get("day") != self.day() or self.kept["card"].get("answered") == self.day():
            return None
        over = {*self.kept["gone"], *(c["id"] for c in self.kept["made"])}
        return next((s for s in self.kept["found"].get("list", []) if s["id"] not in over), None)

    def page(self, private=False):
        return {"on": self.on(), "record": self.record, "changes": self.kept["made"], "next": None if private else self.next()}

    # ---- a theme or bar for a part of the day ----
    def part(self):
        """It changes once, when the part begins, and goes back when it ends. What is
        picked by hand in between stays."""
        picked, was = self.host.picked, self.kept["time"]
        part, want = suggestions.part(self.clock()), {}
        for c in self.kept["made"]:
            if c.get("part") == part:
                want[c.get("kind")] = c.get("value")
        key = "|".join([self.day(), part, want.get("look") or "", want.get("bar") or ""])
        if was.get("key") == key or not was.get("key") and not want:
            return
        back, mine = was.get("back"), was.get("set") or {}
        if back:
            if picked.look == mine.get("look"):
                picked.look, picked.theme, picked.before = back["look"], back["theme"], back["before"]
            for bar in ("open", "closed"):
                if getattr(picked, bar) == mine.get(bar):
                    setattr(picked, bar, back[bar])
        base = picked.saved()
        if want.get("look") and want["look"] != picked.look:
            picked.act("look", want["look"])
        if want.get("bar"):
            picked.act("layout", want["bar"])
        after = picked.saved()
        same = all(after[k] == base[k] for k in ("look", "open", "closed"))
        self.kept["time"] = {"key": key} if same else {"key": key, "back": base, "set": after}
        self.host.changed()

    # ---- the card ----
    def find(self):
        today = self.day()
        if not self.on() or self.now().hour < 9 or self.kept["found"].get("day") == today:
            return
        self.kept["found"] = {"day": today, "list": []}

        def done(rows):
            if isinstance(rows, list):
                self.kept["found"] = {"day": today, "list": [s for s in rows if isinstance(s, dict) and isinstance(s.get("id"), str)]}
            self.host.changed()
        self.host.find({**self.host.has(), "changes": self.kept["made"], "gone": self.kept["gone"]}, done)

    def offer(self):
        if self.blocked:
            if self.up or self.asked:  # It comes back after them.
                self.taken, self.up, self.asked = self.up or self.taken, False, False
                self.host.unask()
            return
        s = self.next()
        if not s or self.up or self.asked or not self.here or not self.taken and self.kept["card"].get("day") == self.day():
            return
        self.asked = s["id"]
        self.host.ask(s["title"], s["why"])

    def hear(self, said):
        """{on, here, blocked} from Quickshell."""
        self.record, self.here, self.blocked = said.get("on") is True, said.get("here") is True, said.get("blocked") is not False
        if not self.record:
            self.close()
        if self.blocked:
            self.offer()

    def close(self):
        if self.up or self.asked:
            self.host.unask()
        self.up = self.taken = self.asked = False

    def act(self, what, name=None):
        if what == "shown":
            if self.asked:
                self.kept["card"] = {"day": self.day(), "id": self.asked}
                self.up, self.taken = True, False
                self.asked = False
        elif what == "closed":  # Closed or looked at is no answer. It asks again tomorrow.
            self.up = self.taken = self.asked = False
            return
        elif what in ("on", "off"):
            self.kept["off"] = what == "off"
            if what == "off":
                self.close()
        elif what in ("try", "no"):
            s = self.next()
            if not s or name and name != s["id"]:
                return
            if what == "try":
                self.kept["made"].append(s)
            else:
                self.kept["gone"].append(s["id"])
            self.kept["card"] = {"day": self.day(), "id": s["id"], "answered": self.day()}
            self.close()
            self.part()
        elif what == "undo":
            if any(c["id"] == name for c in self.kept["made"]):
                self.kept["made"] = [c for c in self.kept["made"] if c["id"] != name]
                self.kept["gone"].append(name)
            self.part()
        else:
            return
        self.host.changed()

    def tick(self):
        self.part()
        self.find()
        self.offer()
